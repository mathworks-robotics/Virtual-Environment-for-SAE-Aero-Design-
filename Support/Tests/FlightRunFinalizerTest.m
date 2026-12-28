classdef FlightRunFinalizerTest < matlab.unittest.TestCase
    % Lifecycle contracts only: no synthetic flight compliance or rule changes.
    properties (TestParameter)
        stopStatus = struct('normal',"ReachedStopTime",'manual',"StopCommand", ...
            'failure',"DiagnosticError")
    end
    methods (Test)
        function delayedMetadataPublishesOnce(testCase)
            [worker,probe]=fixture(testCase,2,"ReachedStopTime",3);
            worker.poll();
            testCase.verifyFalse(worker.Finished);
            testCase.verifyEmpty(probe('Reports'));
            worker.poll();
            worker.poll();
            testCase.verifyTrue(worker.Finished);
            testCase.verifyEqual(worker.Polls,2);
            testCase.verifyNumElements(probe('Reports'),1);
            reports=probe('Reports');
            testCase.verifyEqual(reports{1}.Status,"ReachedStopTime");
        end
        function timeoutNeverInventsNormalTermination(testCase)
            [worker,probe]=fixture(testCase,Inf,"ReachedStopTime",2);
            worker.poll(); worker.poll();
            reports=probe('Reports');
            testCase.verifyNumElements(reports,1);
            testCase.verifyEqual(reports{1}.Status,"");
            testCase.verifySubstring(reports{1}.Message,"not assumed");
            testCase.verifyTrue(worker.Finished);
        end
        function preservesRecordedStatusAndErrors(testCase,stopStatus)
            [worker,probe]=fixture(testCase,1,stopStatus,2);
            probe('Errors')="recorded diagnostic";
            worker.poll();
            reports=probe('Reports');
            testCase.verifyEqual(reports{1}.Status,stopStatus);
            testCase.verifyEqual(reports{1}.Errors,"recorded diagnostic");
        end
        function projectChangeOrReadFailureCannotPublish(testCase)
            probe=newProbe(1,"ReachedStopTime");
            worker=WorkflowSupportInternal.FlightRunFinalizer(@failRead,@(t)capture(probe,t),2);
            testCase.addTeardown(@delete,worker);
            testCase.verifyWarning(@()worker.poll(),'FlightRecord:CompletionFailed');
            testCase.verifyTrue(worker.Finished);
            testCase.verifyEmpty(probe('Reports'));
        end
        function cancellationDoesNotReadOrPublish(testCase)
            [worker,probe]=fixture(testCase,1,"ReachedStopTime",2);
            worker.cancel(); worker.poll();
            testCase.verifyEqual(worker.Polls,0);
            testCase.verifyEmpty(probe('Reports'));
        end
        function timerCompletesAndCleansItself(testCase)
            [worker,probe]=fixture(testCase,2,"ReachedStopTime",3);
            before=timerfindall('Tag','SAEFlightFinalization');
            worker.start();
            testCase.verifyTrue(await(worker));
            testCase.verifyNumElements(probe('Reports'),1);
            testCase.verifyEqual(timerfindall('Tag','SAEFlightFinalization'),before);
        end
        function pendingSnapshotCanOnlyBeClaimedOnce(testCase)
            [key,first,~]=registryFixture(testCase);
            flightRunSession('begin',key,first);
            testCase.verifyEqual(flightRunSession('take',key),first);
            testCase.verifyEmpty(flightRunSession('take',key));
        end
        function oldCompletionDoesNotStealNewAttempt(testCase)
            [key,first,second]=registryFixture(testCase);
            flightRunSession('begin',key,first);
            flightRunSession('take',key);
            flightRunSession('begin',key,second);
            result=flightRunSession('retain',"",first);
            testCase.verifyTrue(result.Added);
            testCase.verifyFalse(result.Latest);
            testCase.verifyEqual(flightRunSession('pending',key),second);
            testCase.verifyError(@()flightRunSession('get'),'FlightRecord:RunUnavailable');
            flightRunSession('take',key);
            result=flightRunSession('retain',"",second);
            testCase.verifyTrue(result.Latest);
            testCase.verifyEqual(flightRunSession('get'),second);
        end
        function duplicateCompletionCannotRewriteRecord(testCase)
            [key,first,~]=registryFixture(testCase);
            flightRunSession('begin',key,first);
            flightRunSession('take',key);
            flightRunSession('retain',"",first);
            changed=first; changed.Unexpected="replacement";
            result=flightRunSession('retain',"",changed);
            testCase.verifyFalse(result.Added);
            testCase.verifyEqual(flightRunSession('get',first.RunID),first);
        end
        function abandonedNewAttemptDoesNotFallBack(testCase)
            [key,first,second]=registryFixture(testCase);
            flightRunSession('begin',key,first);
            flightRunSession('take',key);
            flightRunSession('begin',key,second);
            flightRunSession('abandon',key);
            result=flightRunSession('retain',"",first);
            testCase.verifyFalse(result.Latest);
            testCase.verifyError(@()flightRunSession('get'),'FlightRecord:RunUnavailable');
        end
    end
end

function [worker,probe]=fixture(testCase,readyAfter,status,maxPolls)
probe=newProbe(readyAfter,status);
worker=WorkflowSupportInternal.FlightRunFinalizer(@()readProbe(probe),@(t)capture(probe,t),maxPolls);
testCase.addTeardown(@delete,worker);
end
function probe=newProbe(readyAfter,status)
probe=containers.Map('KeyType','char','ValueType','any');
probe('ReadyAfter')=readyAfter; probe('Status')=status;
probe('Reads')=0; probe('Reports')={}; probe('Errors')="";
end
function termination=readProbe(probe)
probe('Reads')=probe('Reads')+1;
status="";
if probe('Reads')>=probe('ReadyAfter'), status=probe('Status'); end
termination=struct('Status',status,'Message',"recorded event",'Errors',probe('Errors'));
end
function capture(probe,termination)
probe('Reports')=[probe('Reports'),{termination}]; %#ok<NASGU> Map has handle semantics.
end
function termination=failRead
termination=struct; %#ok<NASGU> This fixture always throws after declaring its output.
error('FlightRecord:ProjectChanged','Project switched before finalization.');
end
function completed=await(worker)
started=tic;
while ~worker.Finished && toc(started)<5, pause(0.05); end
completed=worker.Finished;
end
function [key,first,second]=registryFixture(testCase)
old=[];
try
    old=flightRunSession('get');
catch exception
    if ~strcmp(exception.identifier,'FlightRecord:RunUnavailable'), rethrow(exception); end
end
key="FinalizerTest_"+erase(WorkflowSupportInternal.LocalRuntime.uuid,'-');
first=struct('RunID',"Run_"+key+"_1");
second=struct('RunID',"Run_"+key+"_2");
testCase.addTeardown(@restoreRegistry,key,first,second,old);
end
function restoreRegistry(key,first,second,old)
flightRunSession('abandon',key);
flightRunSession('remove',first.RunID); flightRunSession('remove',second.RunID);
if ~isempty(old), flightRunSession('finish',"",old); end
end
