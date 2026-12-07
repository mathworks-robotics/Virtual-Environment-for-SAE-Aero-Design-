classdef DatcomSetupCompatibilityTest < matlab.unittest.TestCase
    % Real native setup, isolated from the user's base workspace and receipts.
    methods (Test)
        function nativeSetupCreatesCanonicalStructures(testCase)
            names=evalin('base','who');
            [data,helpers,receipt]=runSetup;
            testCase.verifyEqual(sort(string(fieldnames(data))),sort( ...
                ["geometry";"mass";"initial";"aeroData";"propulsionData";"actuatorData";"simulation"]));
            testCase.verifyEmpty(helpers);
            testCase.verifyFalse(isfield(data.initial,'Mass'));
            testCase.verifyFalse(isfield(data.initial,'Inertia'));
            testCase.verifyTrue(isfield(data.mass,'Inertia'));
            testCase.verifyEqual(data.aeroData.rudderData.Beta,(-15:3:15)',AbsTol=1e-12);
            testCase.verifySize(data.aeroData.rudderData.Cn,[51 11]);
            testCase.verifyWarningFree(@()validateAerodynamicTables(data.aeroData));
            testCase.verifyWarningFree(@()validateActuatorParameters(data.actuatorData,data.propulsionData));
            testCase.verifyEqual(receipt.Workflow,"DATCOM");
            testCase.verifyEqual(receipt.InputFiles, ...
                ["Example/astdatcom.out";"Example/Example_AircraftData.xlsx"]);
            testCase.verifyEqual(evalin('base','who'),names);
        end
        function responseControlsMatchExcel(testCase)
            datcom=responseBindings("setupData_DATCOM.mlx");
            excel=responseBindings("setupData_Excel_Template.mlx");
            testCase.verifyEqual(height(datcom),13);
            testCase.verifyEqual(sortrows(datcom,'Field'),sortrows(excel,'Field'));
            testCase.verifyEqual(datcom.Literal,datcom.Text);
            testCase.verifyEqual(str2double(datcom.Literal),datcom.Value,AbsTol=1e-12);
            testCase.verifyEqual(str2double(datcom.Literal),datcom.DefaultValue,AbsTol=1e-12);
            testCase.verifyTrue(all(datcom.Type=="editField" & datcom.ValueType=="Double"));
            testCase.verifyTrue(all(datcom.ExecutionModel=="Section"));
            testCase.verifyTrue(all(datcom.SingleLine));
        end
        function betaMaximumControlAndResetAgree(testCase)
            [paragraphs,codes]=nativeCode("setupData_DATCOM.mlx");
            index=find(contains(codes,'setupInputs.Rudder.BetaSweep ='),1);
            control=betaMaximumControl(paragraphs{index});
            context=jsondecode(attribute(control,'context'));
            lines=splitlines(string(codes{index}));
            line=char(lines(str2double(attribute(control,'startOffsetLine'))+1));
            first=str2double(attribute(control,'startColumn'))+1;
            last=str2double(attribute(control,'endColumn'));
            testCase.verifyEqual(line(first:last),'15');
            testCase.verifyEqual(attribute(control,'text'),'15');
            testCase.verifyEqual(context.data.value,15,AbsTol=1e-12);
            testCase.verifyEqual(str2double(string(context.data.defaultValue)),15,AbsTol=1e-12);
        end
        function responseEditsAreNotResetLater(testCase)
            [~,codes]=nativeCode("setupData_DATCOM.mlx");
            surface=codes{find(contains(codes,'actuatorData.Aileron.TimeConstant_s'),1)};
            propulsion=codes{find(contains(codes,'actuatorData.Throttle.TimeConstant_s ='),1)};
            fields=responseBindings("setupData_DATCOM.mlx").Field;
            [actual,expected]=editedResponses(surface,propulsion,fields);
            testCase.verifyEqual(actual,expected,AbsTol=1e-12);
        end
        function importedSinglePointBetaFailsBeforeModelCompile(testCase)
            root=submissionProjectRoot;
            geometry=struct('MAC',0.195,'Span',0.95,'Area',0.185);
            testCase.verifyError(@()importInvalidBeta(fullfile(root,'Example','astdatcom.out'),geometry), ...
                'AerodynamicTables:InvalidAxis');
        end
    end
end

function [data,helpers,receipt]=runSetup
setup=aircraftSetupSession('get'); configuration=aircraftConfigurationSession('get');
restore=onCleanup(@()restoreSessions(setup,configuration));
geometry=struct; mass=struct; initial=struct; aeroData=struct;
propulsionData=struct; actuatorData=struct; simulation=struct;
evalc('run(fullfile(submissionProjectRoot,"SETUP","setupData_DATCOM.mlx"));');
data=struct('geometry',geometry,'mass',mass,'initial',initial,'aeroData',aeroData, ...
    'propulsionData',propulsionData,'actuatorData',actuatorData,'simulation',simulation);
helpers=intersect(string(who),["datcomFile","datcomMRC","elev","ail","rud", ...
    "setupInputs","setupAircraft","projectInfo","validationFile","aeroDataFile","propulsionSheet"]);
receipt=aircraftSetupSession('get');
end

function restoreSessions(setup,configuration)
aircraftSetupSession('set',setup); aircraftConfigurationSession('set',configuration);
end

function [paragraphs,codes]=nativeCode(name)
xml=WorkflowSupportInternal.LocalRuntime.archiveText(fullfile(submissionProjectRoot,'SETUP',name),'matlab/document.xml');
paragraphs=regexp(xml,'(?s)<w:p>.*?</w:p>','match');
paragraphs=paragraphs(contains(paragraphs,'<![CDATA['));
codes=cellfun(@(p)regexp(p,'(?s)(?<=<!\[CDATA\[).*?(?=\]\]>)','match','once'), ...
    paragraphs,'UniformOutput',false);
end

function value=attribute(control,name)
match=regexp(control,['w:name="' name '"\s+w:val="([^"]*)"'],'tokens','once');
assert(~isempty(match),'DatcomTest:Control','Missing control attribute %s.',name);
value=strrep(strrep(match{1},'&quot;','"'),'&amp;','&');
end

function bindings=responseBindings(name)
[paragraphs,codes]=nativeCode(name);
rows=cell(0,9);
for index=1:numel(codes)
    lines=splitlines(string(codes{index}));
    controls=regexp(paragraphs{index},'(?s)<mc:AlternateContent[^>]*>.*?</mc:AlternateContent>','match');
    for k=1:numel(controls)
        control=controls{k};
        line=char(lines(str2double(attribute(control,'startOffsetLine'))+1));
        assignment=regexp(line,'^(actuatorData\.\w+\.\w+|propulsionData\.Dynamics\.\w+)\s*=','tokens','once');
        if isempty(assignment), continue; end
        first=str2double(attribute(control,'startColumn'))+1;
        last=str2double(attribute(control,'endColumn'));
        context=jsondecode(attribute(control,'context'));
        rows(end+1,:)={string(assignment{1}),string(line(first:last)), ...
            string(attribute(control,'text')),context.data.value, ...
            str2double(string(context.data.defaultValue)),string(context.type), ...
            string(context.data.valueType),string(context.data.executionModel), ...
            strcmp(attribute(control,'startOffsetLine'),attribute(control,'endOffsetLine'))}; %#ok<AGROW>
    end
end
bindings=cell2table(rows,'VariableNames',{'Field','Literal','Text','Value', ...
    'DefaultValue','Type','ValueType','ExecutionModel','SingleLine'});
end

function control=betaMaximumControl(paragraph)
controls=regexp(paragraph,'(?s)<mc:AlternateContent[^>]*>.*?</mc:AlternateContent>','match');
match=cellfun(@(c)strcmp(attribute(c,'startOffsetLine'),'7') && ...
    strcmp(attribute(c,'startColumn'),'19'),controls);
assert(nnz(match)==1); control=controls{match};
end

function [actual,expected]=editedResponses(surface,propulsion,fields)
expected=zeros(numel(fields),1);
for index=1:numel(fields)
    expected(index)=0.11+index/100;
    if contains(fields(index),'RiseRate'), expected(index)=220; end
    if contains(fields(index),'FallRate'), expected(index)=-230; end
    pattern="(?m)^"+regexptranslate('escape',fields(index))+"\s*=\s*-?\d+(?:\.\d+)?;";
    replacement=fields(index)+" = "+string(expected(index))+";";
    surface=regexprep(surface,pattern,replacement);
    propulsion=regexprep(propulsion,pattern,replacement);
end
geometry=struct; actuatorData=struct; propulsionData=struct; %#ok<NASGU>
setupInputs=struct('Project',currentProject); %#ok<NASGU>
eval(surface); eval(propulsion);
validateActuatorParameters(actuatorData,propulsionData);
actual=zeros(numel(fields),1);
for index=1:numel(fields), actual(index)=eval(fields(index)); end
end

function importInvalidBeta(file,geometry)
importer=@()importDatcomData(file,geometry,0.205,"Mach",0.1,"Altitude",5000, ...
    "CLde_perDeg",0.04,"Cmde_perDeg",-0.015,"Clda_perDeg",0.002, ...
    "CYdr_perDeg",0.003,"Cndr_perDeg",-0.001,"BetaSweep",-15); %#ok<NASGU> Used by evalc below.
evalc('importer();');
end
