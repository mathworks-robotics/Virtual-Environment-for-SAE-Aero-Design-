classdef testChallenge2027Scene < matlab.unittest.TestCase
    % Student EXE-only scene contract; no renderer or flight is required.
    % MAT-rendering checks are retained with the parked fallback assets.
    properties (TestParameter)
        lineEnding=struct('LF',char(10),'CRLF',char([13 10]))
    end
    methods (Test)
        function sharedMetricLayout(testCase)
            layout=challenge2027Layout;
            testCase.verifyEqual(layout.CoordinateSystem,"Local Cartesian Z-up; runway along +X");
            testCase.verifyEqual(layout.WorldOrigin_m,[0 0 0],AbsTol=1e-12);
            testCase.verifyEqual(layout.Runway.Size_m,[200 12],AbsTol=1e-12);
            testCase.verifyEqual(layout.Runway.BoundsXY_m,[-7 193;-6 6],AbsTol=1e-12);
            testCase.verifyEqual(layout.RangeRadii_m,[200 500 1000 1500 2000],AbsTol=1e-12);
        end
        function sharedDlzDefinition(testCase)
            layout=challenge2027Layout; pad=layout.DLZ;
            testCase.verifyEqual(pad.Size_m,[2.4384 2.4384],AbsTol=1e-12);
            testCase.verifyEqual(pad.CenterXY_m,[450 300],AbsTol=1e-12);
            testCase.verifyEqual(pad.SheetCount,2);
            testCase.verifyTrue(pad.VisualizationOnly);
            testCase.verifyTrue(pad.VisibleForAllClasses);
            testCase.verifyEqual(pad.RuleClass,"Advanced");
        end
        function metadataOnlyDependencies(testCase)
            files=challenge2027RuntimeFiles;
            testCase.verifyEqual(files,["Support/Visualization/Scene/setupChallenge2027.m"; ...
                "Support/Visualization/Scene/challenge2027RuntimeFiles.m";"Support/Visualization/Scene/challenge2027Layout.m"]);
            testCase.verifyTrue(all(isfile(fullfile(currentProject().RootFolder,files))));
            testCase.verifyTrue(all(ismember(files,projectPackageAllowlist)));
            testCase.verifyFalse(any(endsWith(files,[".mat",".png"])));
        end
        function bakedLayoutIntegrityContract(testCase)
            [~,manifest]=flightHudRuntimeFiles;
            testCase.verifyTrue(manifest.StaticAirfield.Included);
            testCase.verifyEqual(manifest.StaticAirfield.LayoutContractVersion,2);
            testCase.verifyEqual(string({manifest.StaticAirfield.SourceInputs.Path}), ...
                "Support/Visualization/Scene/challenge2027Layout.m");
            testCase.verifyWarningFree(@()WorkflowSupportInternal.FlightHudInstaller.verifyLayout( ...
                currentProject().RootFolder,manifest));
        end
        function sourceOnlyCheckoutAcceptsReleasedLayout(testCase,lineEnding)
            [root,file,lfText]=sourceOnlyCheckout(testCase);
            bytes=unicode2native(strrep(lfText,newline,lineEnding),'UTF-8');
            writeBytes(file,bytes);
            testCase.verifyError(@()flightHudRuntimeInfo(Root=root),'FlightHUD:MissingRuntime');
            fid=fopen(file,'rb');
            closer=onCleanup(@()fclose(fid));
            testCase.verifyEqual(fread(fid,Inf,'*uint8'),bytes(:));
        end
        function layoutEditBlocksDownload(testCase)
            [root,file,lfText]=sourceOnlyCheckout(testCase);
            windowsText=strrep(lfText,newline,sprintf('\r\n'));
            writeBytes(file,unicode2native([windowsText ' '],'UTF-8'));
            testCase.verifyError(@()flightHudRuntimeInfo(Root=root),'FlightHUD:SceneChanged');
        end
        function mixedLineEndingsBlockDownload(testCase)
            [root,file,lfText]=sourceOnlyCheckout(testCase);
            firstLF=find(lfText==newline,1);
            mixedText=[lfText(1:firstLF-1) char(13) lfText(firstLF:end)];
            writeBytes(file,unicode2native(mixedText,'UTF-8'));
            testCase.verifyError(@()flightHudRuntimeInfo(Root=root),'FlightHUD:SceneChanged');
        end
        function fallbackAssetsAreNotStudentFiles(testCase)
            files=projectPackageAllowlist;
            sceneFiles=files(startsWith(files,"Support/Visualization/UEVisualization/"));
            testCase.verifyFalse(any(endsWith(sceneFiles,[".mat",".png",".jpg"])));
            testCase.verifyFalse(any(contains(sceneFiles,["/Source/","previewChallenge2027"])));
        end
    end
end

function [root,file,lfText]=sourceOnlyCheckout(testCase)
fixture=testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
root=string(fixture.Folder);
projectRoot=currentProject().RootFolder;
mkdir(fullfile(root,'resources','project'));
mkdir(fullfile(root,'Support','Visualization','Scene'));
copyfile(fullfile(projectRoot,'resources','virtualEnvironment.json'),fullfile(root,'resources'));
copyfile(fullfile(projectRoot,'Virtual_Environment.prj'),root);
copyfile(fullfile(projectRoot,'Support','prepareSubmission.m'),fullfile(root,'Support'));
relative="Support/Visualization/Scene/challenge2027Layout.m";
lfText=strrep(fileread(fullfile(projectRoot,relative)),sprintf('\r\n'),newline);
file=fullfile(root,relative);
end

function writeBytes(file,bytes)
fid=fopen(file,'wb');
closer=onCleanup(@()fclose(fid));
fwrite(fid,bytes,'uint8');
end
