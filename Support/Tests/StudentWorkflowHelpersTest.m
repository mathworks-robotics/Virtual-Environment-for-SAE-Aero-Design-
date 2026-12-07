classdef StudentWorkflowHelpersTest < matlab.unittest.TestCase
    % Focused contracts for the student-facing refactor. No flight is run.
    properties (TestParameter)
        invalidSimulation = {[],struct,struct('Results',[]), ...
            struct('Results',struct('Report',"text")), ...
            struct('Results',struct('ReviewSchemaVersion',2,'Report',"text"))}
        loadingMode = {"Use setup (same loading)","Select loading method"}
        setupFile = {"setupData_Excel_Template.mlx","setupData_DATCOM.mlx"}
    end
    methods (Test)
        function setupCompletionDoesNotOpenValidation(testCase,setupFile)
            [receipt,opened,selection]=setupWithoutValidation(testCase,setupFile);
            testCase.verifyFalse(opened);
            testCase.verifyEqual(receipt.File,"SETUP/"+setupFile);
            testCase.verifyEmpty(fieldnames(selection));
        end
        function rejectsMissingReview(testCase,invalidSimulation)
            testCase.verifyError(@()requireFlightReview(invalidSimulation), ...
                'FlightAnalysisReport:ReviewRequired');
        end
        function returnsOnlySelectedReview(testCase)
            review=struct('ReviewSchemaVersion',1,'Report',"Selected flight",'RunID',"Run_selected");
            testCase.verifyEqual(requireFlightReview(struct('Results',review)),review);
        end
        function unusedLoadingFieldsAreIgnored(testCase,loadingMode)
            testCase.verifyEqual(buildAircraftLoadingProfile(loadingMode,"bad","bad"), ...
                struct('Mode',loadingMode));
        end
        function modeOnlyDoesNotNeedInactiveVariables(testCase)
            testCase.verifyEqual(buildAircraftLoadingProfile("Team supplied"), ...
                struct('Mode',"Team supplied"));
        end
        function parsesExplicitLoading(testCase)
            profile=buildAircraftLoadingProfile("Team supplied", ...
                "[0.2,0,0.004]","[[0.1,0,0],[0,0.2,0],[0,0,0.3]]");
            testCase.verifyEqual(profile.CGBody_m,[0.2;0;0.004],AbsTol=1e-12);
            testCase.verifyEqual(profile.Inertia_kgm2,diag([0.1 0.2 0.3]),AbsTol=1e-12);
        end
        function missingLoadingStaysMissing(testCase)
            profile=buildAircraftLoadingProfile("Team supplied","[null,null,null]","invalid");
            testCase.verifyTrue(all(isnan(profile.CGBody_m)));
            testCase.verifyTrue(all(isnan(profile.Inertia_kgm2)));
        end
        function missingSetupUsesExistingError(testCase)
            testCase.verifyError(@()validatePreparedAircraft(struct,struct,struct,struct), ...
                'validateDesign:MissingSetupData');
        end
        function excelKeepsFourNamedImports(testCase)
            file=fullfile(submissionProjectRoot,'SETUP','setupData_Excel_Template.mlx');
            model=matlab.internal.livecode.FileModel.fromFile(file);
            calls=regexp(model.Code,"importAeroData\(setupInputs.AeroDataFile, '([^']+)'\)",'tokens');
            testCase.verifyEqual(string([calls{:}]), ...
                ["Elevator","Rudder","Aileron","StabilityDerivatives"]);
        end
        function exampleLoaderHasNoSessionSideEffects(testCase)
            before=aircraftSetupSession('get');
            names=evalin('base','who');
            [~,~,~,~,actuators]=FlightWorkflowTestSupport.createSubmissionExampleAircraft;
            testCase.verifyEqual(aircraftSetupSession('get'),before);
            testCase.verifyEqual(evalin('base','who'),names);
            testCase.verifyEqual(actuators,defaultActuatorData);
        end
        function preparationHelpersAreTrackedAndShipped(testCase)
            files=["Support/AircraftSetup/completeAircraftSetup.m"; ...
                "Support/AircraftSetup/importDatcomAerodynamics.m"; ...
                "Support/CompetitionValidation/buildAircraftLoadingProfile.m"; ...
                "Support/CompetitionValidation/validatePreparedAircraft.m"];
            identity=configurationRulesIdentity;
            testCase.verifyTrue(all(ismember(files,identity.Path)));
            testCase.verifyTrue(all(ismember(files,projectPackageAllowlist)));
            fixture="Support/Tests/+FlightWorkflowTestSupport/createSubmissionExampleAircraft.m";
            testCase.verifyTrue(ismember(fixture,projectPackageAllowlist));
            testCase.verifyFalse(any(startsWith(identity.Path,"Support/Tests/")));
            testCase.verifyEmpty(which('createSubmissionExampleAircraft'));
            testCase.verifyEmpty(which('createSubmissionExample'));
            allowlist=projectPackageAllowlist;
            testCase.verifyEqual(sort(allowlist(startsWith(allowlist,"Example/"))), ...
                sort(["Example/astdatcom.out";"Example/Example_AircraftData.xlsx"; ...
                "Example/Joystick_Calibration_Example.mat"]));
        end
    end
end

function [receipt,opened,selection]=setupWithoutValidation(testCase,file) %#ok<INUSD> file is consumed by evalc.
oldSetup=aircraftSetupSession('get');
oldSelection=aircraftConfigurationSession('get');
target=fullfile(submissionProjectRoot,'Validation','validateSAEAeroDesign.mlx');
documents=matlab.desktop.editor.getAll;
original=documents(strcmpi(string({documents.Filename}),target));
testCase.assumeFalse(any([original.Modified]),'Save the validation page before this UI-routing test.');
restore=onCleanup(@()restoreSetupTest(oldSetup,oldSelection,target,~isempty(original)));
if ~isempty(original), original.close; end
geometry=struct; initial=struct; aeroData=struct; propulsionData=struct; %#ok<NASGU>
evalc('run(fullfile(submissionProjectRoot,"SETUP",file));');
receipt=aircraftSetupSession('get');
selection=aircraftConfigurationSession('get');
documents=matlab.desktop.editor.getAll;
opened=any(strcmpi(string({documents.Filename}),target));
end

function restoreSetupTest(setup,selection,target,wasOpen)
aircraftSetupSession('set',setup);
aircraftConfigurationSession('set',selection);
documents=matlab.desktop.editor.getAll;
current=documents(strcmpi(string({documents.Filename}),target));
if wasOpen && isempty(current)
    matlab.desktop.editor.openDocument(target);
elseif ~wasOpen && ~isempty(current) && ~current.Modified
    current.close;
end
end
