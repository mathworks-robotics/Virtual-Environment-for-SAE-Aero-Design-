function tests = testSubmissionMissionAssets
%TESTSUBMISSIONMISSIONASSETS Isolated synthetic file-policy tests; no simulation.
tests=functiontests(localfunctions);
end

function setup(testCase)
root=string(tempname); mkdir(root);
testCase.TestData.Root=root;
testCase.addTeardown(@removeFixture,root);
paths=submissionAssetPaths;
mkdir(fullfile(root,paths.FlightFolder)); mkdir(fullfile(root,paths.ReportFolder));
info=newSubmissionInfo;
info.Team=struct('Name',"Team_Alpha",'University',"Test",'Country',"Test",'Number',"0101");
info.Competition.Event="East"; info.Competition.Class="Micro";
for mission=1:2
    record=recordForMission(mission,"East");
    file=fullfile(root,paths.MissionFiles(mission));
    writeRecord(file,record);
    info.Flights(mission,1)=struct('RunID',record.RunID,'File',paths.MissionFiles(mission));
    info.Assets.(sprintf('Mission%02dSHA256',mission))=fileHash(file);
end
info.Assets.ReportFile=paths.ReportFolder+"/"+submissionIdentityName(info)+".pdf";
% Deliberately not a PDF document: this proves report contents are not parsed.
writeBytes(fullfile(root,info.Assets.ReportFile),'isolated filename-only test fixture');
info.Assets.ReportSHA256=fileHash(fullfile(root,info.Assets.ReportFile));
testCase.TestData.Info=info;
end

function testExactFilesAndReportNameOnly(testCase)
result=check(testCase);
verifyTrue(testCase,result.Ready,strjoin(result.Issues.Message));
verifyEqual(testCase,result.ExpectedReport,"East_Micro_0101_TeamAlpha.pdf");
end

function testMissingMission(testCase)
delete(fullfile(testCase.TestData.Root,submissionAssetPaths().MissionFiles(2)));
result=check(testCase);
verifyFalse(testCase,result.Ready);
verifyTrue(testCase,any(contains(result.Issues.Message,"Mission02_Competition.mat")));
end

function testExtraFileAndNestedFolder(testCase)
folder=fullfile(testCase.TestData.Root,submissionAssetPaths().FlightFolder);
writeBytes(fullfile(folder,'notes.txt'),'extra'); mkdir(fullfile(folder,'extra'));
result=check(testCase);
verifyFalse(testCase,result.Ready);
verifyTrue(testCase,any(contains(result.Issues.Message,"notes.txt")));
end

function testIncorrectMissionCase(testCase)
root=testCase.TestData.Root;
paths=submissionAssetPaths;
movefile(fullfile(root,paths.MissionFiles(1)),fullfile(root,paths.FlightFolder,'wrong.mat'));
movefile(fullfile(root,paths.FlightFolder,'wrong.mat'),fullfile(root,paths.FlightFolder,'mission01_sealevel.mat'));
verifyFalse(testCase,check(testCase).Ready);
end

function testMissingReport(testCase)
delete(fullfile(testCase.TestData.Root,testCase.TestData.Info.Assets.ReportFile));
verifyFalse(testCase,check(testCase).Ready);
end

function testExtraReportAndWrongName(testCase)
folder=fullfile(testCase.TestData.Root,submissionAssetPaths().ReportFolder);
writeBytes(fullfile(folder,'Report.pdf'),'extra');
result=check(testCase); verifyFalse(testCase,result.Ready);
verifyTrue(testCase,any(contains(result.Issues.Message,"Report.pdf")));
verifyTrue(testCase,any(contains(result.Issues.Message,"East_Micro_0101_TeamAlpha.pdf")));
end

function testReportNonPdfAndFolderRejected(testCase)
folder=fullfile(testCase.TestData.Root,submissionAssetPaths().ReportFolder);
writeBytes(fullfile(folder,'notes.txt'),'extra'); mkdir(fullfile(folder,'figures'));
verifyFalse(testCase,check(testCase).Ready);
end

function testChangedReportRequiresReselection(testCase)
writeBytes(fullfile(testCase.TestData.Root,testCase.TestData.Info.Assets.ReportFile),'changed');
result=check(testCase); verifyFalse(testCase,result.Ready);
verifyTrue(testCase,any(contains(result.Issues.Message,"changed or was not selected")));
end

function testEastRejectsWestAndFortWorth(testCase)
record=recordForMission(2,"West");
verifyError(testCase,@()submissionMissionEnvironment(2,"East",record),'Submission:MissionEnvironment');
record.Configuration.EnvironmentSelection="Aero Design East TX - Fort Worth (1.3x)";
record.Configuration.SubmissionEnvironment="SAE_East";
verifyError(testCase,@()submissionMissionEnvironment(2,"East",record),'Submission:MissionEnvironment');
end

function testSeaLevelRejectsCustomAndWrongSlot(testCase)
record=recordForMission(2,"East");
verifyError(testCase,@()submissionMissionEnvironment(1,"East",record),'Submission:MissionEnvironment');
record.Configuration.EnvironmentSelection="Custom environment";
verifyError(testCase,@()submissionMissionEnvironment(1,"East",record),'Submission:MissionEnvironment');
end

function testWestAccepted(testCase)
record=recordForMission(2,"West");
verifyEqual(testCase,submissionMissionEnvironment(2,"West",record),"Aero Design West - Van Nuys CA (1.1x)");
end

function testDuplicateRunIDsRejected(testCase)
root=testCase.TestData.Root; info=testCase.TestData.Info;
record=recordForMission(2,"East"); record.RunID=info.Flights(1).RunID;
file=fullfile(root,submissionAssetPaths().MissionFiles(2)); writeRecord(file,record);
info.Assets.Mission02SHA256=fileHash(file);
result=validateSubmissionAssets(info,Root=root);
verifyFalse(testCase,result.Ready);
verifyTrue(testCase,any(contains(result.Issues.Message,"different recorded Run IDs")));
end

function testChangedMissionRequiresReselection(testCase)
record=recordForMission(1,"East"); record.Analysis.Status="Incomplete";
writeRecord(fullfile(testCase.TestData.Root,submissionAssetPaths().MissionFiles(1)),record);
verifyFalse(testCase,check(testCase).Ready);
end

function testSavedAnalysisCandidateKeepsOriginalIDAndPurpose(testCase)
file=fullfile(testCase.TestData.Root,submissionAssetPaths().MissionFiles(1));
before=fileHash(file); record=readSubmissionCandidate(file);
verifyEqual(testCase,record.RunID,"Run_Fixture_1");
verifyEqual(testCase,record.SavePurpose,"analysis");
verifyFalse(testCase,record.SavedForSubmission);
verifyEqual(testCase,fileHash(file),before);
end

function testMetadataChangeInvalidatesReportName(testCase)
info=testCase.TestData.Info; info.Team.Number="0202";
result=validateSubmissionAssets(info,Root=testCase.TestData.Root);
verifyFalse(testCase,result.Ready);
verifyEqual(testCase,result.ExpectedReport,"East_Micro_0202_TeamAlpha.pdf");
end

function testLegacyDraftNeedsExplicitAssetSelection(testCase)
info=rmfield(testCase.TestData.Info,'Assets'); info.SchemaVersion=3;
result=validateSubmissionAssets(info,Root=testCase.TestData.Root);
verifyFalse(testCase,result.Ready);
verifyTrue(testCase,any(contains(result.Issues.Message,"confirm the flight")));
end

function testCancelCreatesNothing(testCase)
info=testCase.TestData.Info;
[actual,preview]=importSubmissionMission(info,1,"does-not-exist",Confirm="cancel");
verifyEqual(testCase,actual,info); verifyEmpty(testCase,fieldnames(preview));
[actual,preview]=importSubmissionReport(info,"does-not-exist",Confirm="cancel");
verifyEqual(testCase,actual,info); verifyEmpty(testCase,fieldnames(preview));
end

function result=check(testCase)
result=validateSubmissionAssets(testCase.TestData.Info,Root=testCase.TestData.Root);
end

function record=recordForMission(mission,event)
folder="SeaLevelStandard";
if mission==2, folder="SAE_"+event; end
record=struct('SchemaVersion',1,'RunID',"Run_Fixture_"+mission, ...
    'SavePurpose',"analysis",'SavedForSubmission',false,'DataStatus',"Available", ...
    'FlightData',table([0;1],VariableNames={'Time_s'}),'Analysis',struct('Status',"Complete"), ...
    'Configuration',struct('EnvironmentSelection',submissionMissionEnvironment(mission,event), ...
        'Environment',struct('Name',folder),'SubmissionEnvironment',folder, ...
        'DesignValidation',struct('OverallStatus',"Fail")));
end

function writeRecord(file,flightRecord)
save(file,'flightRecord','-v7.3');
end

function writeBytes(file,text)
fid=fopen(file,'w'); closer=onCleanup(@()fclose(fid)); fprintf(fid,'%s',text);
end

function hash=fileHash(file)
fid=fopen(file,'rb'); closer=onCleanup(@()fclose(fid));
digest=WorkflowSupportInternal.Sha256; digest.update(fread(fid,Inf,'*uint8'));
hash=lower(string(reshape(dec2hex(typecast(digest.digest(),'uint8'),2).',1,[])));
end

function removeFixture(folder)
canonical=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(folder)));
assert(startsWith(lower(canonical),lower(string(WorkflowSupportInternal.LocalRuntime.canonicalPath(tempdir))+filesep)));
if isfolder(canonical), rmdir(canonical,'s'); end
end
