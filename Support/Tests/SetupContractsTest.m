classdef SetupContractsTest < matlab.unittest.TestCase
    properties (TestParameter)
        setupFile = {"setupData_Excel_Template.mlx","setupData_DATCOM.mlx"}
    end
    methods (Test)
        function finalSectionCanRunAgain(testCase,setupFile)
            [before,after,leftovers]=runTwice(setupFile);
            testCase.verifyEqual(after,before);
            testCase.verifyEmpty(leftovers);
        end
        function canonicalInputsTakePrecedence(testCase)
            input=struct('mass',struct('Empty',1), ...
                'initial',struct('Actuators',struct('Aileron_deg',1)), ...
                'simulation',struct('Contact',struct('Marker',2), ...
                'Protection',struct('Marker',3)));
            testCase.verifyEqual(missionAircraftInputs(input),input);
        end
        function conflictingAliasesAreRejected(testCase)
            input=struct('initial',struct('Actuators',struct('Aileron_deg',1)), ...
                'actuatorInitial',struct('Aileron_deg',2));
            testCase.verifyError(@()missionAircraftInputs(input),'AircraftParameters:Conflict');
        end
        function reportingDoesNotChangeSelection(testCase)
            before=aircraftConfigurationSession('get');
            report=struct('OverallStatus',"Pass",'PassedChecks',table, ...
                'FailedChecks',table,'EvidenceRequired',table);
            configuration=struct('Validation',struct('Report',report),'Aircraft',struct);
            actual=showAircraftValidation(configuration,struct);
            testCase.verifyEqual(actual.OverallStatus,"Pass");
            testCase.verifyEqual(aircraftConfigurationSession('get'),before);
        end
        function oldCalibrationModelsAreNotShipped(testCase)
            files=projectPackageAllowlist;
            testCase.verifyFalse(any(ismember(files,["Calibration/Calibrate_InputDevice.slx", ...
                "Calibration/Controller_Output.slx"])));
        end
        function anotherSetupReceiptIsRejected(testCase)
            preserveSessions(testCase);
            nativeAircraft("setupData_Excel_Template.mlx");
            testCase.verifyError(@()requireAircraftSetup('SETUP/setupData_DATCOM.mlx'), ...
                'AircraftSetup:SourceMismatch');
        end
        function changedSourcesCannotBeRecaptured(testCase)
            preserveSessions(testCase);
            aircraft=nativeAircraft("setupData_Excel_Template.mlx");
            receipt=aircraftSetupSession('get');
            receipt.SourceIdentity.SHA256(1)="changed";
            aircraftSetupSession('set',receipt);
            testCase.verifyError(@()prepareAircraftSetup("Excel",receipt.File,aircraft, ...
                SourceFiles=receipt.InputFiles,OpenValidation=false),'AircraftSetup:SourcesChanged');
        end
        function loadingRestoreCanBeCancelled(testCase)
            preserveSessions(testCase);
            [configuration,receipt]=changedLoading(testCase);
            testCase.verifyError(@()prepareAircraftSetup("Excel",receipt.File,configuration.Aircraft, ...
                SourceFiles=receipt.InputFiles,Restore="cancel",OpenValidation=false), ...
                'AircraftSetup:RestoreCancelled');
            testCase.verifyEqual(aircraftConfigurationSession('get'),configuration);
        end
        function loadingRestoreUsesOriginalSetup(testCase)
            preserveSessions(testCase);
            [configuration,receipt]=changedLoading(testCase);
            actual=prepareAircraftSetup("Excel",receipt.File, ...
                aircraftParameterSchema(configuration.Aircraft,"structured"), ...
                SourceFiles=receipt.InputFiles,Restore="restore",OpenValidation=false);
            testCase.verifyEqual(configurationFingerprint(actual,struct,"design"),receipt.AircraftFingerprint);
            testCase.verifyEmpty(fieldnames(aircraftConfigurationSession('get')));
        end
        function extensionlessSetupPathRemainsSupported(testCase)
            preserveSessions(testCase);
            aircraft=nativeAircraft("setupData_Excel_Template.mlx");
            receipt=aircraftSetupSession('get');
            actual=prepareAircraftSetup("Excel",fullfile(submissionProjectRoot,'SETUP','setupData_Excel_Template'), ...
                aircraft,SourceFiles=receipt.InputFiles,OpenValidation=false);
            testCase.verifyEqual(configurationFingerprint(actual,struct,"design"),receipt.AircraftFingerprint);
        end
        function legacyCompletionAdapterRemainsCompatible(testCase)
            preserveSessions(testCase);
            aircraft=aircraftParameterSchema(nativeAircraft("setupData_Excel_Template.mlx"),"legacy");
            receipt=aircraftSetupSession('get');
            [geometry,mass,initial,aeroData,propulsionData,actuatorData,simulation]= ...
                completeAircraftSetup("Excel",receipt.File,aircraft.geometry,aircraft.initial, ...
                aircraft.aeroData,aircraft.propulsionData,aircraft.actuatorData,receipt.InputFiles);
            actual=struct('geometry',geometry,'mass',mass,'initial',initial,'aeroData',aeroData, ...
                'propulsionData',propulsionData,'actuatorData',actuatorData,'simulation',simulation);
            testCase.verifyEqual(configurationFingerprint(actual,struct,"design"),receipt.AircraftFingerprint);
        end
    end
end

function [before,after,leftovers]=runTwice(file)
setupBefore=aircraftSetupSession('get');
selectionBefore=aircraftConfigurationSession('get');
restore=onCleanup(@()restoreSessions(setupBefore,selectionBefore));
geometry=struct; mass=struct; initial=struct; aeroData=struct;
propulsionData=struct; actuatorData=struct; simulation=struct;
evalc('run(fullfile(submissionProjectRoot,"SETUP",file));');
before=configurationFingerprint(struct('geometry',geometry,'mass',mass,'initial',initial, ...
    'aeroData',aeroData,'propulsionData',propulsionData,'actuatorData',actuatorData,'simulation',simulation),struct);
document=matlab.internal.livecode.FileModel.fromFile(fullfile(submissionProjectRoot,'SETUP',file));
sections=string({document.Sections.Code});
finalSection=sections(contains(sections,'prepareAircraftSetup('));
assert(isscalar(finalSection));
evalc(char(finalSection));
after=configurationFingerprint(struct('geometry',geometry,'mass',mass,'initial',initial, ...
    'aeroData',aeroData,'propulsionData',propulsionData,'actuatorData',actuatorData,'simulation',simulation),struct);
leftovers=intersect(string(who),["setupInputs","projectInfo","aeroDataFile","propulsionSheet","elev","ail","rud"]);
end
function restoreSessions(setup,selection)
aircraftSetupSession('set',setup); aircraftConfigurationSession('set',selection);
end

function preserveSessions(testCase)
setup=aircraftSetupSession('get'); selection=aircraftConfigurationSession('get');
testCase.addTeardown(@()restoreSessions(setup,selection));
end
function aircraft=nativeAircraft(file) %#ok<INUSD> consumed by run in evalc.
geometry=struct; mass=struct; initial=struct; aeroData=struct;
propulsionData=struct; actuatorData=struct; simulation=struct;
evalc('run(fullfile(submissionProjectRoot,"SETUP",file));');
aircraft=struct('geometry',geometry,'mass',mass,'initial',initial, ...
    'aeroData',aeroData,'propulsionData',propulsionData,'actuatorData',actuatorData,'simulation',simulation);
end
function [configuration,receipt]=changedLoading(testCase)
aircraft=nativeAircraft("setupData_Excel_Template.mlx");
receipt=aircraftSetupSession('get');
cg=aircraft.geometry.CGBody;
selection=struct('Name',"SAE AERO DESIGN",'Class',"Advanced",'Year',2027, ...
    'Payload',struct('TotalMass_kg',aircraft.mass.Payload+0.1), ...
    'LoadingProfile',struct('Mode',"Team supplied",'CGBody_m',[cg.X cg.Y cg.Z], ...
    'Inertia_kgm2',aircraft.mass.Inertia));
configuration=completeAircraftValidation(aircraft,selection);
testCase.addTeardown(@()removeConfiguration(configuration.SavedFile));
end
function removeConfiguration(file)
assert(startsWith(file,"Configurations/Configuration_") && ~contains(file,'..'));
delete(fullfile(submissionProjectRoot,file));
end
