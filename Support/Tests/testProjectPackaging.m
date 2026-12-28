function tests = testProjectPackaging
%TESTPROJECTPACKAGING Synthetic packaging-policy tests; open Virtual_Environment.prj first.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
project = matlab.project.rootProject;
assert(~isempty(project),'Open Virtual_Environment.prj first.');
testCase.TestData.Root = string(project.RootFolder);
end

function testRequiredSceneFiles(testCase)
runtime = challenge2027RuntimeFiles;
verifyEqual(testCase,sum(endsWith(runtime,[".mat",".png"])),0);
verifyEqual(testCase,numel(runtime),3);
verifyTrue(testCase,all(ismember(runtime,projectPackageAllowlist)));
verifyTrue(testCase,all(isfile(fullfile(testCase.TestData.Root,runtime))));
end

function testRenamedModelAndShortcut(testCase)
root=testCase.TestData.Root;
file=fullfile(root,'Simulation','FlightSimualtion.slx');
verifyTrue(testCase,isfile(file));
verifyFalse(testCase,isfile(fullfile(root,'Simulation','SimulationDemo.slx')));
files=projectPackageAllowlist;
verifyTrue(testCase,ismember("Simulation/FlightSimualtion.slx",files));
verifyFalse(testCase,ismember("Simulation/SimulationDemo.slx",files));
shortcuts=currentProject().Shortcuts;
matches=arrayfun(@(item)strcmpi(item.File,file),shortcuts);
verifyEqual(testCase,sum(matches),1);
verifyEqual(testCase,string(shortcuts(matches).Name),"3. Launch simulation model");
end

function testSceneSetupPreservesVisualizerChoice(testCase)
hadVisualizer=evalin('base','exist(''visualization'',''var'')==1');
hadScene=evalin('base','exist(''challenge2027'',''var'')==1');
visualizer=[]; scene=[];
if hadVisualizer, visualizer=evalin('base','visualization'); end
if hadScene, scene=evalin('base','challenge2027'); end
cleanup=onCleanup(@()restoreVariables(hadVisualizer,visualizer,hadScene,scene));
for choice=["Off","3D Animation","Unreal Engine"]
    assignin('base','visualization',choice);
    result=setupChallenge2027;
    verifyEqual(testCase,evalin('base','visualization'),choice);
    verifyEqual(testCase,result.UniqueTextureCount,14);
    verifyEqual(testCase,result.StaticSceneBackend,"Unreal Executable");
    verifyEqual(testCase,result.SceneFile,"");
    verifyEmpty(testCase,result.TextureFiles);
    verifyTrue(testCase,result.VisualBoundariesOnly);
end
end

function restoreVariables(hadVisualizer,visualizer,hadScene,scene)
if hadVisualizer, assignin('base','visualization',visualizer); else, evalin('base','clear visualization'); end
if hadScene, assignin('base','challenge2027',scene); else, evalin('base','clear challenge2027'); end
end

function testNoPrivateOrGeneratedFiles(testCase)
files = projectPackageAllowlist;
verifyEqual(testCase,numel(unique(files)),numel(files));
verifyFalse(testCase,any(ismember(files,["AGENTS.md","Layout.jpg"])));
verifyFalse(testCase,any(startsWith(files,"AeroSandbox_Pipeline/")));
verifyEqual(testCase,files(startsWith(files,"Docs/")), ...
    ["Docs/Rules_161027_MathWorks SAE Aero Design Simulation Challenge 2027.docx"; ...
     "Docs/Simulation_Duration_Requirement.txt"]);
verifyFalse(testCase,any(endsWith(files,"SAE_Aero_Design_2027_Requirements.md")));
for prefix = ["Evaluator/","CAD/","work/","Work_MW/","ParkedWork/","Results/","Results_1/","Submission/","Configurations/",".git/"]
    verifyFalse(testCase,any(startsWith(files,prefix,'IgnoreCase',true)));
end
for suffix = [".autosave",".bak",".original",".slxc",".mp4",".avi"]
    verifyFalse(testCase,any(endsWith(files,suffix,'IgnoreCase',true)));
end
end

function testPublicPreviewIsReadOnly(testCase)
root = testCase.TestData.Root;
before = dir(fullfile(root,'Work','Packages','**','*'));
plan = buildProjectPackage('public');
after = dir(fullfile(root,'Work','Packages','**','*'));
verifyEqual(testCase,after,before);
verifyEqual(testCase,plan.Status,"Preview");
verifyTrue(testCase,ismember(".gitattributes",plan.Files.Path));
verifyEmpty(testCase,plan.FlightFiles);
verifyEqual(testCase,strlength(plan.Files.SHA256),repmat(64,height(plan.Files),1));
verifyEqual(testCase,sum(endsWith(plan.Files.Path,'.prj')),1);
verifyFalse(testCase,any(startsWith(plan.Files.Path,'Submission/')));
end

function testCancelDoesNotRequireAFlight(testCase)
result = buildProjectPackage("submission",Confirm="cancel");
verifyEqual(testCase,result.Status,"Cancelled");
verifyEqual(testCase,result.Archive,"");
end

function testSubmissionRequiresSelection(testCase)
verifyError(testCase,@() planProjectPackage("submission"),'ProjectPackage:SelectFlight');
end

function testPublicRejectsFlightSelection(testCase)
verifyError(testCase,@() planProjectPackage("public", ...
    FlightFiles="Submission/SeaLevelStandard/Run_Test.mat"),'ProjectPackage:PublicFlightData');
end

function testRejectsTraversal(testCase)
verifyError(testCase,@() planProjectPackage("submission", ...
    FlightFiles="Submission/../Evaluator/private.mat"),'ProjectPackage:InvalidPath');
end

function testRejectsAbsolutePath(testCase)
verifyError(testCase,@() planProjectPackage("submission", ...
    FlightFiles=fullfile(testCase.TestData.Root,'README.md')),'ProjectPackage:InvalidPath');
end

function testRejectsNonSubmissionFile(testCase)
verifyError(testCase,@() planProjectPackage("submission", ...
    FlightFiles="Example/Joystick_Calibration_Example.mat"),'ProjectPackage:InvalidFlightPath');
end
