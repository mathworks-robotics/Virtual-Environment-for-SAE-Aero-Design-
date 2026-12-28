function tests = testAircraftConfiguration
%TESTAIRCRAFTCONFIGURATION Synthetic configuration and flight-link regression.
tests=functiontests(localfunctions);
end

function testFieldOrderDoesNotMatter(testCase)
[aircraft,competition]=fixture;
other=orderfields(aircraft,flipud(fieldnames(aircraft)));
verifyEqual(testCase,configurationFingerprint(aircraft,competition),configurationFingerprint(other,competition));
end

function testTeamIdentityDoesNotInvalidate(testCase)
[aircraft,competition]=fixture;
other=competition; other.Team=struct('Name',"Another Team",'Number',"009");
verifyEqual(testCase,configurationFingerprint(aircraft,competition),configurationFingerprint(aircraft,other));
end

function testEnvironmentInitialPoseDoesNotInvalidate(testCase)
[aircraft,competition]=fixture;
other=aircraft; other.initial.Xe=[0 0 -240]; other.initial.Heading=1;
other.initial.Unreal=struct('NEDToRunway',eye(3));
verifyEqual(testCase,configurationFingerprint(aircraft,competition),configurationFingerprint(other,competition));
end

function testAircraftAndPayloadChangesInvalidate(testCase)
[aircraft,competition]=fixture;
original=configurationFingerprint(aircraft,competition);
other=aircraft; other.initial.Mass.Payload=4;
verifyNotEqual(testCase,original,configurationFingerprint(other,competition));
other=aircraft; other.initial.Inertia(1)=2;
verifyNotEqual(testCase,original,configurationFingerprint(other,competition));
other=aircraft; other.aeroData.CLmax=1.4;
verifyNotEqual(testCase,original,configurationFingerprint(other,competition));
other=aircraft; other.actuatorInitial=struct('Aileron',2);
verifyNotEqual(testCase,original,configurationFingerprint(other,competition));
competition.Payload.EmptyBottleMasses_kg=[0.6 0.5];
verifyNotEqual(testCase,original,configurationFingerprint(aircraft,competition));
end

function testClassChangeInvalidates(testCase)
[aircraft,competition]=fixture;
other=competition; other.Class="Micro";
verifyNotEqual(testCase,configurationFingerprint(aircraft,competition),configurationFingerprint(aircraft,other));
other.Name="Unsupported competition";
verifyNotEqual(testCase,configurationFingerprint(aircraft,competition),configurationFingerprint(aircraft,other));
end

function testNonfiniteAndShapePreserved(testCase)
competition=struct;
one=struct('aeroData',struct('Value',NaN));
two=struct('aeroData',struct('Value',Inf));
verifyNotEqual(testCase,configurationFingerprint(one,competition),configurationFingerprint(two,competition));
one.aeroData.Value=[1 2]; two.aeroData.Value=[1;2];
verifyNotEqual(testCase,configurationFingerprint(one,competition),configurationFingerprint(two,competition));
two.aeroData.Value=single([1 2]);
verifyNotEqual(testCase,configurationFingerprint(one,competition),configurationFingerprint(two,competition));
end

function testTablesAndUnsupportedObjects(testCase)
[aircraft,competition]=fixture;
aircraft.aeroData.RawData=table([1;2],VariableNames={'CL'});
other=aircraft; other.aeroData.RawData.CL(2)=3;
verifyNotEqual(testCase,configurationFingerprint(aircraft,competition),configurationFingerprint(other,competition));
aircraft.aeroData.Callback=@sin;
verifyError(testCase,@()configurationFingerprint(aircraft,competition),'AircraftConfiguration:UnsupportedType');
end

function testFreshValidationAndStaleData(testCase)
configuration=validated;
status=aircraftConfigurationStatus(configuration);
verifyEqual(testCase,status.Status,"Current"); verifyEqual(testCase,status.DesignStatus,"Pass");
changed=configuration.Aircraft; changed.geometry.Area=0.8;
status=aircraftConfigurationStatus(configuration,changed,configuration.Competition);
verifyEqual(testCase,status.Status,"Needs revalidation");
verifyEqual(testCase,status.DesignStatus,"NotEvaluated");
end

function testStaleRulesAndSources(testCase)
configuration=validated;
configuration.Validation.RulesIdentity.SHA256(1)="old";
status=aircraftConfigurationStatus(configuration);
verifyEqual(testCase,status.Status,"Needs revalidation");
configuration=validated;
configuration.Validation.SourceFiles.SHA256(1)="old";
status=aircraftConfigurationStatus(configuration);
verifyEqual(testCase,status.Status,"Needs revalidation");
end

function testMissingSetupAndPathRejection(testCase)
[aircraft,competition]=fixture;
verifyError(testCase,@()createAircraftConfiguration(struct,competition,"Excel"),'AircraftConfiguration:MissingSetup');
verifyError(testCase,@()createAircraftConfiguration(aircraft,competition,"Excel", ...
    SourceFiles="../outside.xlsx"),'ProjectPackage:InvalidPath');
verifyError(testCase,@()createAircraftConfiguration(aircraft,competition,"Excel", ...
    SourceFiles="README.md"),'AircraftConfiguration:SourceNotAllowed');
end

function testCancelDoesNotWrite(testCase)
configuration=validated;
root=currentProject().RootFolder;
before=dir(fullfile(root,'Configurations','*'));
verifyEqual(testCase,saveAircraftConfiguration(configuration,Confirm="cancel"),"");
verifyEqual(testCase,dir(fullfile(root,'Configurations','*')),before);
end

function testLegacyFlightIsNotSilentlyLinked(testCase)
configuration=validated;
match=compareFlightConfiguration(configuration,struct('Configuration',struct));
verifyEqual(testCase,match.Status,"Unlinked recording");
end

function testFlightValuesMustMatch(testCase)
configuration=validated;
snapshot=struct('Aircraft',configuration.Aircraft,'Competition',configuration.Competition);
snapshot.ConfigurationLink=struct('ConfigurationID',configuration.ConfigurationID, ...
    'Fingerprint',configuration.Fingerprint,'Status',"Current");
record=struct('Configuration',snapshot);
verifyEqual(testCase,compareFlightConfiguration(configuration,record).Status,"Match");
record.Configuration.Aircraft.initial.Mass.Payload=99;
verifyEqual(testCase,compareFlightConfiguration(configuration,record).Status,"Mismatch");
end

function testUnsupportedCompetitionNeverBecomesPass(testCase)
[aircraft,~]=fixture;
configuration=createAircraftConfiguration(aircraft,struct('Name',"Other"),"DATCOM");
verifyError(testCase,@()validateAircraftConfiguration(configuration),'validateDesign:InvalidCompetition');
end

function configuration=validated
[aircraft,competition]=fixture;
configuration=createAircraftConfiguration(aircraft,competition,"Excel");
evalc('configuration=validateAircraftConfiguration(configuration);');
end

function [aircraft,competition]=fixture
aircraft.geometry=struct('Area',0.5,'AR',8,'CG_percentMAC',25,'Span',2,'MAC',0.2,'Length',2,'PropRadius_m',0.1);
aircraft.initial=struct('Mass',struct('Empty',4,'Payload',3,'GrossTO',7),'Inertia',eye(3));
aircraft.propulsionData=struct('maxThrust_N',100,'Throttle',[0 100], ...
    'motorCount',2,'propellerCount',2,'motorToPropRPMRatio',1,'batteryCells',4,'batteryCapacity_mAh',2200);
aircraft.aeroData=struct('CLmax',1.2,'CLalpha_perDeg',0.1,'CD0',0.03,'stallCaptured',true);
competition=struct('Name',"SAE AERO DESIGN",'Year',2027,'Class',"Regular", ...
    'Payload',struct('EmptyBottleMasses_kg',[0.5 0.6],'FilledBottleMasses_kg',1.9));
end
