function tests = testSourceFreshness
% Synthetic fixtures only. Never edit the team's setup or input workbooks.
tests = functiontests(localfunctions);
end

function testBlankLinesRemainCurrent(testCase)
[cfg,files,cleanup] = fixture; %#ok<ASGLU>
oldBytes = submissionFileHash(files(1));
writeSource(files(1),sprintf('value = 1;\n\nnext = 2;\n'));
verifyNotEqual(testCase,submissionFileHash(files(1)),oldBytes);
verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Current");
evalc('refreshed=validateAircraftConfiguration(cfg);');
verifyEqual(testCase,refreshed.SourceIdentity,cfg.SourceIdentity);
verifyNotEqual(testCase,refreshed.SourceFiles,cfg.SourceFiles);
end

function testSavedValueChangeInvalidates(testCase)
[cfg,files,cleanup] = fixture; %#ok<ASGLU>
writeSource(files(1),sprintf('value = 2;\nnext = 2;\n'));
verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Needs revalidation");
verifyError(testCase,@()validateAircraftConfiguration(cfg),'AircraftConfiguration:SourceChanged');
end

function testUnsavedValueChangeIsRejected(testCase)
[cfg,files,cleanup] = fixture; %#ok<ASGLU>
doc=matlab.desktop.editor.openDocument(fullfile(submissionProjectRoot,files(1)));
doc.Text=sprintf('value = 2;\nnext = 2;\n');
verifyTrue(testCase,doc.Modified);
verifyError(testCase,@()createAircraftConfiguration(cfg.Aircraft,cfg.Competition,"Excel", ...
    SetupFile=files(1),SourceFiles=files(2)),'AircraftConfiguration:UnsavedSource');
verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Needs revalidation");
verifyTrue(testCase,doc.Modified); % Guard must not save or discard changes.
end

function testUnsavedBlankLineDoesNotForceSave(testCase)
[cfg,files,cleanup] = fixture; %#ok<ASGLU>
before=submissionFileHash(files(1));
doc=matlab.desktop.editor.openDocument(fullfile(submissionProjectRoot,files(1)));
doc.Text=sprintf('value = 1;\n\nnext = 2;\n');
verifyTrue(testCase,doc.Modified);
current=createAircraftConfiguration(cfg.Aircraft,cfg.Competition,"Excel", ...
    SetupFile=files(1),SourceFiles=files(2));
verifyEqual(testCase,current.SourceIdentity,cfg.SourceIdentity);
verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Current");
verifyEqual(testCase,submissionFileHash(files(1)),before);
verifyTrue(testCase,doc.Modified);
end

function testInputFileChangesStillInvalidate(testCase)
[cfg,files,cleanup] = fixture; %#ok<ASGLU>
writeSource(files(2),sprintf('value\n99\n'));
verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Needs revalidation");
end

function testContinuationBlankLineIsNotIgnored(testCase)
[cfg,files,cleanup] = fixture; %#ok<ASGLU>
writeSource(files(1),sprintf('value = 1 + ...\n2;\n'));
cfg=createAircraftConfiguration(cfg.Aircraft,cfg.Competition,"Excel", ...
    SetupFile=files(1),SourceFiles=files(2));
evalc('cfg=validateAircraftConfiguration(cfg);');
writeSource(files(1),sprintf('value = 1 + ...\n\n2;\n'));
verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Needs revalidation");
end

function testMatrixShapeAndStringChangesAreSignificant(testCase)
[cfg,files,cleanup] = fixture; %#ok<ASGLU>
for pair={ {sprintf('value = [1 2];\n'),sprintf('value = [1;2];\n')}, ...
        {sprintf('value = "a b";\n'),sprintf('value = "ab";\n')} }
    values=pair{1}; writeSource(files(1),values{1});
    cfg=createAircraftConfiguration(cfg.Aircraft,cfg.Competition,"Excel", ...
        SetupFile=files(1),SourceFiles=files(2));
    evalc('cfg=validateAircraftConfiguration(cfg);');
    writeSource(files(1),values{2});
    verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Needs revalidation");
end
end

function testLegacyRecordsRemainByteStrict(testCase)
[cfg,files,cleanup] = fixture; %#ok<ASGLU>
cfg=rmfield(cfg,'SourceIdentity');
cfg.Validation=rmfield(cfg.Validation,'SourceIdentity');
verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Current");
writeSource(files(1),sprintf('value = 1;\n\nnext = 2;\n'));
verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Needs revalidation");
verifyError(testCase,@()validateAircraftConfiguration(cfg),'AircraftConfiguration:SourceChanged');
end

function [cfg,files,cleanup] = fixture
root=submissionProjectRoot;
prefix="Example/SourceFreshness_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-');
files=prefix+[".m";".csv"];
cleanup=onCleanup(@()removeFixtures(root,files));
writeSource(files(1),sprintf('value = 1;\nnext = 2;\n'));
writeSource(files(2),sprintf('value\n1\n'));
[geometry,initial,aeroData,propulsionData]=FlightWorkflowTestSupport.createSubmissionExampleAircraft;
aircraft=struct('geometry',geometry,'initial',initial, ...
    'aeroData',aeroData,'propulsionData',propulsionData);
competition=struct('Name',"SAE AERO DESIGN",'Class',"Advanced",'Year',2027);
cfg=createAircraftConfiguration(aircraft,competition,"Excel",SetupFile=files(1),SourceFiles=files(2));
evalc('cfg=validateAircraftConfiguration(cfg);');
end

function writeSource(file,code)
fid=fopen(fullfile(submissionProjectRoot,file),'w','n','UTF-8');
assert(fid>=0); closer=onCleanup(@()fclose(fid));
fprintf(fid,'%s',code);
end

function removeFixtures(root,files)
for file=reshape(files,1,[])
    assert(startsWith(file,"Example/SourceFreshness_") && ~contains(file,'..'));
    absolute=fullfile(root,file);
    doc=matlab.desktop.editor.findOpenDocument(absolute);
    if ~isempty(doc), doc.closeNoPrompt; end % Only this test's generated files.
    if isfile(absolute), delete(absolute); end
end
end
