classdef FlightHudDownloadTest < matlab.unittest.TestCase
    % Offline transfer checks: no network, runtime launch or installation.
    methods (Test)
        function installedSummaryIncludesRuntimeVersion(testCase)
            report=struct('Status',"Installed",'Version',"test-runtime-v1",'ErrorID',"");
            lines=WorkflowSupportInternal.FlightHudInstaller.summary(report);
            testCase.verifyEqual(lines,"Virtual Environment - Unreal runtime test-runtime-v1: installed and verified.");
        end
        function failedSummaryGivesActionWithoutRawError(testCase)
            report=struct('Status',"Failed",'Version',"test-runtime-v1", ...
                'ErrorID',"FlightHUD:DownloadVersion",'Message',"Lengthy fixture diagnostics");
            lines=WorkflowSupportInternal.FlightHudInstaller.summary(report);
            testCase.verifyEqual(numel(lines),4);
            testCase.verifyTrue(any(contains(lines,"matching project/runtime release")));
            testCase.verifyTrue(any(contains(lines,'checkFlightHudRuntime(Mode="details")')));
            testCase.verifyFalse(any(contains(lines,report.Message)));
        end
        function cancelledSummaryNeverClaimsInstalled(testCase)
            report=struct('Status',"Cancelled",'Version',"test-runtime-v1",'ErrorID',"FlightHUD:DownloadCancelled");
            lines=WorkflowSupportInternal.FlightHudInstaller.summary(report);
            testCase.verifyTrue(any(contains(lines,"download cancelled")));
            testCase.verifyFalse(any(contains(lines,"installed and verified")));
        end
        function detailsReusesLastReportWithoutWorkspaceAliases(testCase)
            before=evalin('base','who');
            first=[]; savedReport=[];
            evalc('first=checkFlightHudRuntime(Mode="check");');
            evalc('savedReport=checkFlightHudRuntime(Mode="details");');
            testCase.verifyEqual(savedReport,first);
            testCase.verifyEqual(evalin('base','who'),before);
        end
        function runtimeJSONContentTypeIsAccepted(testCase)
            testCase.verifyWarningFree(@()WorkflowSupportInternal.SharePointRuntimeClient.checkMediaType( ...
                'Engine/VkLayer_api_dump.json','application/json; charset=utf-8'));
        end
        function jsonErrorForExecutableIsRejected(testCase)
            testCase.verifyError(@()WorkflowSupportInternal.SharePointRuntimeClient.checkMediaType( ...
                'AutoVrtlEnv.exe','application/json'),'FlightHUD:DownloadNotFile');
        end
        function htmlLoginForJSONFileIsRejected(testCase)
            testCase.verifyError(@()WorkflowSupportInternal.SharePointRuntimeClient.checkMediaType( ...
                'Engine/VkLayer_api_dump.json','text/html'),'FlightHUD:DownloadNotFile');
        end
        function completeTransferPreservesBytes(testCase)
            [input,output]=streams(testCase);
            WorkflowSupportInternal.SharePointRuntimeClient.copyStream(input,output,4,4096,1,@(~)[]);
            testCase.verifyEqual(uint8(output.ToArray()),uint8([1 2 3 4]));
        end
        function shortTransferIsRejected(testCase)
            [input,output]=streams(testCase);
            testCase.verifyError(@()WorkflowSupportInternal.SharePointRuntimeClient.copyStream( ...
                input,output,5,4096,1,@(~)[]),'FlightHUD:DownloadSize');
        end
        function oversizedTransferIsRejected(testCase)
            [input,output]=streams(testCase);
            testCase.verifyError(@()WorkflowSupportInternal.SharePointRuntimeClient.copyStream( ...
                input,output,3,4096,1,@(~)[]),'FlightHUD:DownloadSize');
        end
        function cancellationStopsBeforeCopy(testCase)
            [input,output]=streams(testCase);
            testCase.verifyError(@()WorkflowSupportInternal.SharePointRuntimeClient.copyStream( ...
                input,output,4,4096,1,@(~)error('FlightHUD:DownloadCancelled','Cancelled')), ...
                'FlightHUD:DownloadCancelled');
            testCase.verifyEqual(double(output.Length),0);
        end
        function wrongSharingFolderIsRejected(testCase)
            source=struct('SchemaVersion',1,'Provider',"SharePointFolder", ...
                'SharingUrl',"https://example.sharepoint.com/?id=%2Fpersonal%2Fexample%2FDocuments%2FOther", ...
                'RequestTimeoutSeconds',60,'ReadBufferBytes',1048576,'MaximumRedirects',8);
            testCase.verifyError(@()WorkflowSupportInternal.SharePointRuntimeClient.sourceLocation(source), ...
                'FlightHUD:DownloadSource');
        end
    end
end
function [input,output]=streams(testCase)
testCase.assumeTrue(ispc,'The runtime downloader is Windows-only.');
input=System.IO.MemoryStream(uint8([1 2 3 4]));
output=System.IO.MemoryStream;
testCase.addTeardown(@()input.Dispose);
testCase.addTeardown(@()output.Dispose);
end
