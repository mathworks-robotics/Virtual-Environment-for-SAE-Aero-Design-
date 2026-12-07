classdef FlightRunFinalizer < handle
    % Attempt-bounded recorder finalization. No simulation-time decisions.
    properties (SetAccess=private)
        Polls = 0
        Finished = false
        Outcome = "Pending"
    end
    properties (Access=private)
        ReadMetadata
        Complete
        MaxPolls
        Clock = []
        PendingKey = ""
    end
    methods
        function obj=FlightRunFinalizer(readMetadata,complete,maxPolls)
            arguments
                readMetadata (1,1) function_handle
                complete (1,1) function_handle
                maxPolls (1,1) double {mustBeInteger,mustBePositive} = 300
            end
            obj.ReadMetadata=readMetadata;
            obj.Complete=complete;
            obj.MaxPolls=maxPolls;
        end
        function start(obj)
            if obj.Finished || ~isempty(obj.Clock), return; end
            obj.Clock=timer('ExecutionMode','fixedSpacing','Period',0.1, ...
                'StartDelay',0.1,'Tag','SAEFlightFinalization', ...
                'TimerFcn',@(~,~)obj.poll(), ...
                'ErrorFcn',@(~,~)obj.cancel());
            try
                start(obj.Clock);
            catch exception
                % Keep the captured job available for explicit recovery even
                % if the timer service cannot start.
                obj.releaseClock();
                rethrow(exception);
            end
        end
        function poll(obj)
            if obj.Finished, return; end
            obj.Polls=obj.Polls+1;
            try
                termination=obj.ReadMetadata();
                if strlength(strtrim(string(termination.Status)))==0
                    if obj.Polls<obj.MaxPolls, return; end
                    termination.Message="Recorder termination metadata unavailable; normal completion is not assumed.";
                end
                obj.Finished=true;
                obj.untrack();
                obj.releaseClock();
                obj.Complete(termination);
                obj.Outcome="Completed";
            catch exception
                obj.cancel();
                obj.Outcome="Failed";
                warning('FlightRecord:CompletionFailed', ...
                    'Could not finalize this flight: %s',exception.message);
            end
        end
        function cancel(obj)
            obj.Finished=true;
            obj.Outcome="Cancelled";
            obj.untrack();
            obj.releaseClock();
        end
        function delete(obj)
            obj.untrack();
            obj.releaseClock();
        end
    end
    methods (Static)
        function track(root,model,runID,worker)
            % Own the job independently of timer scheduling/lifetime.
            arguments
                root (1,1) string
                model (1,1) string
                runID (1,1) string
                worker (1,1) WorkflowSupportInternal.FlightRunFinalizer
            end
            assert(~worker.Finished && worker.PendingKey=="", ...
                'FlightRecord:InvalidFinalizer','Finalizer is finished or already tracked.');
            entry=struct('Root',root,'Model',model,'RunID',runID,'Worker',worker);
            WorkflowSupportInternal.FlightRunFinalizer.registry('add',runID,entry);
            worker.PendingKey=runID;
        end
        function results=recover(root,model)
            % One synchronous metadata read per matching stopped-model job.
            arguments
                root (1,1) string
                model (1,1) string = ""
            end
            results=table(strings(0,1),strings(0,1),strings(0,1), ...
                'VariableNames',{'RunID','Model','Status'});
            entries=WorkflowSupportInternal.FlightRunFinalizer.registry('list');
            for k=1:numel(entries)
                entry=entries{k};
                sameRoot=strcmp(entry.Root,root);
                if ispc, sameRoot=strcmpi(entry.Root,root); end
                if ~sameRoot || (model~="" && entry.Model~=model), continue; end
                worker=entry.Worker;
                if ~isvalid(worker) || worker.Finished, continue; end
                if bdIsLoaded(entry.Model) && ~strcmp(get_param(entry.Model,'SimulationStatus'),'stopped')
                    status="Model active; deferred";
                else
                    worker.poll();
                    status=worker.Outcome;
                end
                results(end+1,:)={entry.RunID,entry.Model,status}; %#ok<AGROW>
            end
        end
    end
    methods (Access=private)
        function untrack(obj)
            if obj.PendingKey~=""
                WorkflowSupportInternal.FlightRunFinalizer.registry('remove',obj.PendingKey);
                obj.PendingKey="";
            end
        end
        function releaseClock(obj)
            clock=obj.Clock;
            obj.Clock=[];
            if ~isempty(clock) && isvalid(clock)
                stop(clock);
                delete(clock);
            end
        end
    end
    methods (Static, Access=private)
        function value=registry(action,key,entry)
            persistent jobs
            if isempty(jobs), jobs=containers.Map('KeyType','char','ValueType','any'); end
            value=[];
            switch action
                case 'add'
                    assert(~isKey(jobs,char(key)), 'FlightRecord:DuplicateFinalizer', ...
                        'A finalizer already owns this run ID.');
                    jobs(char(key))=entry;
                case 'remove'
                    if isKey(jobs,char(key)), remove(jobs,char(key)); end
                case 'list'
                    value=values(jobs);
            end
        end
    end
end
