classdef ControlSourceTrace
    % Read-only upstream trace from the actuator command input, not block presence.
    methods (Static)
        function source=capture(model)
            sinks=find_system(model,'SearchDepth',2,'LookUnderMasks','all', ...
                'BlockType','SubSystem','Name','Actuator Dynamics');
            source=WorkflowSupportInternal.ControlSourceTrace.trace(-1);
            if ~isscalar(sinks), return; end
            ports=get_param(sinks{1},'PortHandles');
            if numel(ports.Inport)~=1, return; end
            port=WorkflowSupportInternal.ControlSourceTrace.upstream(ports.Inport(1));
            source=WorkflowSupportInternal.ControlSourceTrace.trace(port);
        end
        function source=trace(port,reader)
            arguments
                port (1,1) double
                reader (1,1) function_handle = @WorkflowSupportInternal.ControlSourceTrace.readNode
            end
            [kinds,blocks]=WorkflowSupportInternal.ControlSourceTrace.walk(port,reader,[]);
            kinds=unique(kinds);
            source=struct('Mode',"Unknown",'SourceBlocks',unique(blocks), ...
                'EligibleForScoredSubmission',false);
            if isequal(kinds,"RecordedCommands")
                source.Mode="RecordedCommands";
            elseif isequal(kinds,"RCController")
                source.Mode="RCController";
                % Source identity alone cannot certify who operated the device.
                source=rmfield(source,'EligibleForScoredSubmission');
            elseif any(kinds=="RecordedCommands")
                source.Mode="MixedRecordedCommands";
            end
            if any(kinds=="RecordedCommands"), source.HumanFlown=false; end
        end
    end
    methods (Static, Access=private)
        function [kinds,blocks]=walk(port,reader,visited)
            kinds="Unknown"; blocks=strings(0,1);
            if port<0 || any(visited==port) || numel(visited)>=128, return; end
            node=reader(port);
            blocks=string(node.Block);
            if any(string(node.Kind)==["RecordedCommands","RCController","Unknown"])
                kinds=string(node.Kind);
                return
            end
            if isempty(node.Inputs), return; end
            kinds=strings(0,1); blocks=strings(0,1);
            for input=node.Inputs(:).'
                [kind,block]=WorkflowSupportInternal.ControlSourceTrace.walk(input,reader,[visited port]);
                kinds=[kinds;kind(:)]; %#ok<AGROW>
                blocks=[blocks;block(:)]; %#ok<AGROW>
            end
        end
        function node=readNode(port)
            block=get_param(port,'Parent');
            node=struct('Kind',"Unknown",'Block',string(block),'Inputs',[]);
            if ~strcmp(get_param(block,'Commented'),'off'), return; end
            kind=get_param(block,'BlockType');
            ports=get_param(block,'PortHandles');
            switch kind
                case 'FromWorkspace'
                    node.Kind="RecordedCommands";
                    return
                case 'S-Function'
                    if strcmp(get_param(block,'FunctionName'),'saerojoystick')
                        node.Kind="RCController";
                    end
                    return
                case 'SubSystem'
                    outputs=find_system(block,'SearchDepth',1,'BlockType','Outport');
                    portNumber=get_param(port,'PortNumber');
                    selected=outputs(cellfun(@(p)str2double(get_param(p,'Port'))==portNumber,outputs));
                    if ~isscalar(selected), return; end
                    child=get_param(selected{1},'PortHandles');
                    inputs=child.Inport;
                case 'Inport'
                    parent=get_param(block,'Parent');
                    if strcmp(parent,bdroot(block)), return; end
                    parentPorts=get_param(parent,'PortHandles');
                    index=str2double(get_param(block,'Port'));
                    if index>numel(parentPorts.Inport), return; end
                    inputs=parentPorts.Inport(index);
                case 'ManualSwitch'
                    % sw=1 selects the upper (first) input; sw=0 the second.
                    index=2-str2double(get_param(block,'sw'));
                    if ~ismember(index,[1 2]) || numel(ports.Inport)~=2, return; end
                    inputs=ports.Inport(index);
                case {'BusCreator','BusSelector','Gain','Saturate','RateLimiter', ...
                        'SignalConversion','DataTypeConversion','UnitDelay','TransferFcn','Outport'}
                    inputs=ports.Inport;
                otherwise
                    return % Dynamic routing, missing libraries and unknown sources fail closed.
            end
            node.Kind="Route";
            node.Inputs=arrayfun(@WorkflowSupportInternal.ControlSourceTrace.upstream,inputs);
        end
        function port=upstream(input)
            line=get_param(input,'Line');
            port=-1;
            if line>=0, port=get_param(line,'SrcPortHandle'); end
        end
    end
end
