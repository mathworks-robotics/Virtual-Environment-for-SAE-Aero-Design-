classdef PostProcessingClock < handle
    % Wall-clock diagnostics only. No flight, scoring or workspace mutations.
    properties (Constant)
        RefreshPeriod_s = 1
    end
    properties (SetAccess=private)
        RunID
        StartedUTC
        Stage = "Waiting for recorder"
        Finished = false
    end
    properties (Access=private)
        StartClock
        StageStart = 0
        LastPrinted = -Inf
        Counter = []
        Rows
        Result = struct
    end
    methods
        function obj=PostProcessingClock(runID)
            obj.StartClock=tic;
            obj.RunID=string(runID);
            obj.StartedUTC=string(datetime('now','TimeZone','UTC'));
            obj.Rows=table(strings(0,1),zeros(0,1),zeros(0,1), ...
                'VariableNames',{'Stage','Duration_s','Elapsed_s'});
            obj.tick(true);
        end
        function startCounter(obj)
            if obj.Finished || ~isempty(obj.Counter), return; end
            try
                obj.Counter=timer('ExecutionMode','fixedSpacing', ...
                    'Period',obj.RefreshPeriod_s,'StartDelay',obj.RefreshPeriod_s, ...
                    'BusyMode','drop','Tag','SAEPostProcessingClock', ...
                    'TimerFcn',@(~,~)obj.tick(false));
                start(obj.Counter);
            catch
                % Stage timestamps remain available if timer service is absent.
                obj.stopCounter();
            end
        end
        function stage(obj,name)
            if obj.Finished, return; end
            elapsed=toc(obj.StartClock);
            obj.Rows(end+1,:)={obj.Stage,elapsed-obj.StageStart,elapsed};
            obj.Stage=string(name); obj.StageStart=elapsed;
            obj.tick(true);
        end
        function tick(obj,force)
            if obj.Finished, return; end
            elapsed=toc(obj.StartClock);
            if force || elapsed-obj.LastPrinted>=obj.RefreshPeriod_s
                fprintf('[Post-processing %6.1f s] %s | %s\n',elapsed,obj.Stage,obj.RunID);
                obj.LastPrinted=elapsed;
            end
        end
        function result=finish(obj,status)
            if nargin<2, status="Completed"; end
            if ~obj.Finished
                elapsed=toc(obj.StartClock);
                obj.Rows(end+1,:)={obj.Stage,elapsed-obj.StageStart,elapsed};
                obj.Finished=true; obj.stopCounter();
                obj.Result=struct('RunID',obj.RunID,'StartedUTC',obj.StartedUTC, ...
                    'Status',string(status),'TotalElapsed_s',elapsed,'Stages',obj.Rows, ...
                    'Scope',"From StopFcn (or explicit review) through requested UI drawnow; not a screen-paint measurement.");
                fprintf('[Post-processing %6.1f s] %s | %s\n',elapsed,status,obj.RunID);
            end
            result=obj.Result;
        end
        function delete(obj)
            obj.stopCounter();
        end
    end
    methods (Access=private)
        function stopCounter(obj)
            counter=obj.Counter; obj.Counter=[];
            if ~isempty(counter) && isvalid(counter)
                stop(counter); delete(counter);
            end
        end
    end
end
