function aircraftVisualizationMask(block)
%AIRCRAFTVISUALIZATIONMASK Select one display aircraft; no workspace writes.
mask=Simulink.Mask.get(block);
selection=mask.getParameter('UnrealAircraft');
isUnreal=strcmp(get_param(block,'visualization'),'Unreal Engine');
state='off';
if isUnreal, state='on'; end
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
if ~strcmp(get_param(bdroot(block),'SimulationStatus'),'stopped')
    return
end
choice=find_system(block,'LookUnderMasks','all','FollowLinks','off', ...
    'MatchFilter',@Simulink.match.allVariants,'Tag','AircraftVisualChoice');
scene=find_system(block,'LookUnderMasks','all','FollowLinks','off', ...
    'MatchFilter',@Simulink.match.allVariants,'Tag','AircraftSceneConfiguration');
assert(isscalar(choice)&&isscalar(scene),'AircraftVisualization:ModelContract', ...
    'Expected one aircraft selector and one shared scene configuration.');
switch selection.Value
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
