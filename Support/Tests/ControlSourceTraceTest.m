classdef ControlSourceTraceTest < matlab.unittest.TestCase
    % Pure upstream-routing contracts; actual saved-model trace is also checked.
    methods (Test)
        function directRecordedCommandsAreNotHumanFlight(testCase)
            source=trace({node("RecordedCommands",[],"recorded")});
            testCase.verifyEqual(source.Mode,"RecordedCommands");
            testCase.verifyFalse(source.HumanFlown);
            testCase.verifyFalse(source.EligibleForScoredSubmission);
        end
        function allBusChannelsAreTraced(testCase)
            source=trace({node("Route",[2 3],"bus"), ...
                node("RecordedCommands",[],"aileron"),node("RecordedCommands",[],"elevator")});
            testCase.verifyEqual(source.Mode,"RecordedCommands");
            testCase.verifyEqual(source.SourceBlocks,["aileron";"elevator"]);
        end
        function unselectedRecorderDoesNotMarkSelectedSource(testCase)
            source=trace({node("Route",3,"selected branch"), ...
                node("RecordedCommands",[],"unselected"),node("RCController",[],"hardware")});
            testCase.verifyEqual(source.Mode,"RCController");
            testCase.verifyEqual(source.SourceBlocks,"hardware");
            testCase.verifyFalse(isfield(source,'HumanFlown'));
        end
        function selectedRecorderIgnoresOtherBranch(testCase)
            source=trace({node("Route",2,"selected branch"), ...
                node("RecordedCommands",[],"selected"),node("RCController",[],"unselected")});
            testCase.verifyEqual(source.Mode,"RecordedCommands");
            testCase.verifyEqual(source.SourceBlocks,"selected");
        end
        function mixedBusCannotBecomeLivePilot(testCase)
            source=trace({node("Route",[2 3],"bus"), ...
                node("RecordedCommands",[],"recorded"),node("Unknown",[],"unknown")});
            testCase.verifyEqual(source.Mode,"MixedRecordedCommands");
            testCase.verifyFalse(source.HumanFlown);
            testCase.verifyFalse(source.EligibleForScoredSubmission);
        end
        function unknownAndCyclesFailClosed(testCase)
            source=trace({node("Route",2,"one"),node("Route",1,"two")});
            testCase.verifyEqual(source.Mode,"Unknown");
            testCase.verifyFalse(source.EligibleForScoredSubmission);
            testCase.verifyFalse(isfield(source,'HumanFlown'));
        end
        function disconnectedInputIsUnknown(testCase)
            source=WorkflowSupportInternal.ControlSourceTrace.trace(-1);
            testCase.verifyEqual(source.Mode,"Unknown");
            testCase.verifyFalse(source.EligibleForScoredSubmission);
        end
        function savedModelTraceDoesNotEditModel(testCase)
            testCase.assumeTrue(bdIsLoaded('FlightSimualtion'),'Open the saved main model before this read-only check.');
            dirty=get_param('FlightSimualtion','Dirty');
            source=WorkflowSupportInternal.ControlSourceTrace.capture('FlightSimualtion');
            testCase.verifyTrue(ismember(source.Mode,["Unknown","RCController","RecordedCommands","MixedRecordedCommands"]));
            testCase.verifyEqual(get_param('FlightSimualtion','Dirty'),dirty);
        end
    end
end
function value=node(kind,inputs,block)
value=struct('Kind',kind,'Inputs',inputs,'Block',block);
end
function source=trace(nodes)
source=WorkflowSupportInternal.ControlSourceTrace.trace(1,@(id)nodes{id});
end
