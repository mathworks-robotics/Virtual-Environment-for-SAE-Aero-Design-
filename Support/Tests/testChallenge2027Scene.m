classdef testChallenge2027Scene < matlab.unittest.TestCase
    % Student EXE-only scene contract; no renderer or flight is required.
    % MAT-rendering checks are retained with the parked fallback assets.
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
            testCase.verifyEqual(submissionFileHash(fullfile(currentProject().RootFolder, ...
                'Support','Visualization','Scene','challenge2027Layout.m')), ...
                string(manifest.StaticAirfield.SourceInputs.SHA256));
        end
        function fallbackAssetsAreNotStudentFiles(testCase)
            files=projectPackageAllowlist;
            sceneFiles=files(startsWith(files,"Support/Visualization/UEVisualization/"));
            testCase.verifyFalse(any(endsWith(sceneFiles,[".mat",".png",".jpg"])));
            testCase.verifyFalse(any(contains(sceneFiles,["/Source/","previewChallenge2027"])));
        end
    end
end
