function tests=testNativeActuatorSetup
% Exercise both real native setup files in a function workspace, not base.
tests=functiontests(localfunctions);
end

function testExcel(testCase)
data=runNativeSetup("setupData_Excel_Template.mlx");
verifyFalse(testCase,isfield(data.actuatorData.Throttle,'Limits_pct'));
verifyFalse(testCase,isfield(data.actuatorData.Throttle,'ImmediateZeroCommand'));
verifyEqual(testCase,data.propulsionData.Dynamics,defaultPropulsionDynamics);
verifyWarningFree(testCase,@()validateActuatorParameters(data.actuatorData,data.propulsionData));
end

function testDATCOM(testCase)
data=runNativeSetup("setupData_DATCOM.mlx");
verifyEqual(testCase,data.actuatorData,defaultActuatorData);
verifyEqual(testCase,data.propulsionData.Dynamics,defaultPropulsionDynamics);
verifyWarningFree(testCase,@()validateActuatorParameters(data.actuatorData,data.propulsionData));
end

function testExcelResponseEditFieldBindings(testCase)
% Check actual native control offsets, values and reset defaults, not just code.
[paragraphs,codes]=excelCodeParagraphs;
expected=responseFields;
found=strings(0,1);
for index=1:numel(codes)
    code=codes{index};
    if ~contains(code,["actuatorData.Aileron.","actuatorData.Elevator.", ...
            "actuatorData.Rudder.","actuatorData.Throttle."]), continue; end
    lines=splitlines(string(code));
    controls=regexp(paragraphs{index},'(?s)<mc:AlternateContent[^>]*>.*?</mc:AlternateContent>','match');
    for controlIndex=1:numel(controls)
        control=controls{controlIndex};
        lineIndex=str2double(controlAttribute(control,'startOffsetLine'))+1;
        line=char(lines(lineIndex));
        assignment=regexp(line,'^([\w.]+)\s*=','tokens','once');
        if isempty(assignment) || ~ismember(string(assignment{1}),expected), continue; end
        first=str2double(controlAttribute(control,'startColumn'))+1;
        last=str2double(controlAttribute(control,'endColumn'));
        literal=controlAttribute(control,'text');
        verifyEqual(testCase,line(first:last),literal);
        verifyEqual(testCase,controlAttribute(control,'endOffsetLine'), ...
            controlAttribute(control,'startOffsetLine'));
        context=jsondecode(controlAttribute(control,'context'));
        verifyEqual(testCase,context.type,'editField');
        verifyEqual(testCase,context.data.valueType,'Double');
        verifyEqual(testCase,context.data.executionModel,'Section');
        verifyEqual(testCase,context.data.value,str2double(literal));
        verifyEqual(testCase,str2double(string(context.data.defaultValue)),str2double(literal));
        found(end+1,1)=string(assignment{1}); %#ok<AGROW>
    end
end
verifyEqual(testCase,sort(found),sort(expected));
verifyFalse(testCase,contains(join(string(codes),newline),'propulsionData.actuator.'));
end

function testExcelResponseEditsSurviveInitialization(testCase)
% Exercise modified literals in local copies of the two native code cells.
% No setup file, base workspace, aircraft receipt or submission evidence changes.
[~,codes]=excelCodeParagraphs;
surface=join(string(codes(contains(codes,'actuatorData.Aileron.') | ...
    contains(codes,'actuatorData.Elevator.') | contains(codes,'actuatorData.Rudder.'))),newline);
propulsion=codes{find(contains(codes,'actuatorData.Throttle.TimeConstant_s ='),1)};
fields=responseFields;
values=[0.07;220;-210;0.08;230;-240;0.09;250;-260;0.06;0.25;0.30;0.35];
for index=1:numel(fields)
    pattern="(?m)^"+regexptranslate('escape',fields(index))+"\s*=\s*-?\d+(?:\.\d+)?;";
    replacement=fields(index)+" = "+string(values(index))+";";
    surface=regexprep(surface,pattern,replacement);
    propulsion=regexprep(propulsion,pattern,replacement);
end
[actuators,prop]=evaluateResponseCells(surface,propulsion);
for index=1:numel(fields)
    parts=split(fields(index),'.');
    if parts(1)=="actuatorData", actual=actuators; else, actual=prop; end
    for part=2:numel(parts), actual=actual.(parts(part)); end
    verifyEqual(testCase,actual,values(index));
end
% The native input cells provide a complete dataset without obsolete
% fixed-range or zero-command-cutoff metadata.
verifyFalse(testCase,isfield(actuators.Throttle,'Limits_pct'));
verifyFalse(testCase,isfield(actuators.Throttle,'ImmediateZeroCommand'));
verifyWarningFree(testCase,@()validateActuatorParameters(actuators,prop));
verifyFalse(testCase,isfield(prop,'actuator'));
end

function fields=responseFields
fields=strings(0,1);
for surface=["Aileron","Elevator","Rudder"]
    fields=[fields;"actuatorData."+surface+"."+ ...
        ["TimeConstant_s";"RiseRate_degps";"FallRate_degps"]]; %#ok<AGROW>
end
fields=[fields;"actuatorData.Throttle.TimeConstant_s"; ...
    "propulsionData.Dynamics.ThrustTimeConstant_s"; ...
    "propulsionData.Dynamics.FullScaleRiseTime_s"; ...
    "propulsionData.Dynamics.FullScaleFallTime_s"];
end

function [actuatorData,propulsionData]=evaluateResponseCells(surface,propulsion)
geometry=struct; actuatorData=struct; propulsionData=struct; %#ok<NASGU>
eval(surface);
eval(propulsion);
end

function [paragraphs,codes]=excelCodeParagraphs
file=fullfile(submissionProjectRoot,'SETUP','setupData_Excel_Template.mlx');
xml=WorkflowSupportInternal.LocalRuntime.archiveText(file,'matlab/document.xml');
paragraphs=regexp(xml,'(?s)<w:p>.*?</w:p>','match');
paragraphs=paragraphs(contains(paragraphs,'<![CDATA['));
codes=cellfun(@(p)regexp(p,'(?s)(?<=<!\[CDATA\[).*?(?=\]\]>)','match','once'), ...
    paragraphs,'UniformOutput',false);
end

function value=controlAttribute(control,name)
match=regexp(control,['w:name="' name '"\s+w:val="([^"]*)"'],'tokens','once');
assert(~isempty(match),'NativeActuatorTest:MissingAttribute','Missing native control attribute %s.',name);
value=strrep(match{1},'&quot;','"');
value=strrep(value,'&amp;','&');
end

function data=runNativeSetup(file)
previousSetup=aircraftSetupSession('get');
previousConfiguration=aircraftConfigurationSession('get');
restore=onCleanup(@()restoreSessions(previousSetup,previousConfiguration)); %#ok<NASGU>
% Predeclare structures so script execution is local, including 'initial'
% which is also the name of a Control System Toolbox function.
geometry=struct; initial=struct; aeroData=struct; propulsionData=struct; actuatorData=struct;
evalc('run(fullfile(submissionProjectRoot,"SETUP",file));');
data=struct('geometry',geometry,'initial',initial,'aeroData',aeroData, ...
    'propulsionData',propulsionData,'actuatorData',actuatorData);
end

function restoreSessions(setup,configuration)
aircraftSetupSession('set',setup);
aircraftConfigurationSession('set',configuration);
end
