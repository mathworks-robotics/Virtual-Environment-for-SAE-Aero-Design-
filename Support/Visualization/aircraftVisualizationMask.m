function aircraftVisualizationMask(block,action)
%AIRCRAFTVISUALIZATIONMASK Visualizations mask callbacks; no workspace writes.
% Simulink runs mask callbacks whenever the dialog opens. Searching below the
% mask loads the large 3D libraries, so opening the dialog must not do that.
%   "dialog"      show or hide the Unreal options (default)
%   "scopes"      open or close the plots, only after the checkbox changes
%   "simulation"  apply the display aircraft, camera and plots at simulation start
arguments
    block
    action (1,1) string {mustBeMember(action,["dialog","scopes","simulation"])} = "dialog"
end
persistent shownPlots
switch action
    case "dialog"
        updateDialog(block);
    case "scopes"
        if isempty(shownPlots), shownPlots=configureDictionary("double","string"); end
        key=get_param(block,'Handle');
        state=string(get_param(block,'FlightParam'));
        previous=lookup(shownPlots,key,FallbackValue=state);
        shownPlots(key)=state;
        if previous~=state, applyPlots(block,true); end
    case "simulation"
        applyScene(block);
        applyPlots(block,false);
end
end

function updateDialog(block)
mask=Simulink.Mask.get(block);
selection=mask.getParameter('UnrealAircraft');
state='off';
if strcmp(get_param(block,'visualization'),'Unreal Engine'), state='on'; end
selection.Visible=state;
selection.Enabled='off'; % One supported appearance; retain parameter compatibility.
for name = {'UnrealRenderQuality','UnrealRenderScale','UnrealFrameRate'}
    parameter = mask.getParameter(name{1});
    if ~isempty(parameter)
        parameter.Visible = state;
        parameter.Enabled = state;
    end
end
map=mask.getParameter('AirfieldMapEnabled');
if ~isempty(map), map.Visible='off'; map.Enabled='off'; end
end

function applyPlots(block,openNow)
scopes=find_system(block,'LookUnderMasks','all','FollowLinks','off', ...
    'MatchFilter',@Simulink.match.allVariants,'BlockType','Scope');
state=get_param(block,'FlightParam');
for index=1:numel(scopes)
    setIfDifferent(scopes{index},'OpenAtSimulationStart',state);
    if openNow, set_param(scopes{index},'Open',state); end
end
end

function applyScene(block)
choice=find_system(block,'LookUnderMasks','all','FollowLinks','off', ...
    'MatchFilter',@Simulink.match.allVariants,'Tag','AircraftVisualChoice');
scene=find_system(block,'LookUnderMasks','all','FollowLinks','off', ...
    'MatchFilter',@Simulink.match.allVariants,'Tag','AircraftSceneConfiguration');
assert(isscalar(choice)&&isscalar(scene),'AircraftVisualization:ModelContract', ...
    'Expected one aircraft selector and one shared scene configuration.');
switch get_param(block,'UnrealAircraft')
    case {'Indra_Falcons','Custom Aircraft'}
        label='CustomAircraft'; actor='CustomAircraft'; viewpoint='Custom';
        translation='[-3 0 1.05]'; rotation='[0 -19.5 0]'; radians='[0 -19.5*pi/180 0]';
    otherwise
        error('AircraftVisualization:UnknownAircraft','The supported aircraft appearance is Indra_Falcons.');
end
setIfDifferent(choice{1},'LabelModeActiveChoice',label);
% Refresh the stock block through its own callback, not by editing a linked
% mask's TypeOptions. Its cached list otherwise omits actors in new variants.
setIfDifferent(scene{1},'vehTagList', ...
    '{''Custom'';''Scene Origin'';''CustomAircraft''}');
setIfDifferent(scene{1},'vehTag',actor);
setIfDifferent(scene{1},'ViewpointName',viewpoint);
setIfDifferent(scene{1},'AttachedCameraRelativeTranslation',translation);
setIfDifferent(scene{1},'AttachedCameraRelativeRotation',rotation);
setIfDifferent(scene{1},'tmountOffset',translation);
setIfDifferent(scene{1},'rmountOffset',radians);
end

function setIfDifferent(block,name,value)
if ~strcmp(get_param(block,name),value)
    set_param(block,name,value);
end
end
