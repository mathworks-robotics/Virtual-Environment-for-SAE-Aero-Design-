function [aircraft, competition] = resolveMissionLoading(baseAircraft, competition)
%RESOLVEMISSIONLOADING Pure base-aircraft + single-flight loading resolver.
% No workspace, model or file changes. Payload mass comes from the selected
% competition inputs, never a second editable total. Loaded CG coordinates
% use the setup datum/axes; inertia is the full tensor about the loaded CG.
arguments
    baseAircraft (1,1) struct
    competition (1,1) struct
end
if ~isfield(competition,'LoadingProfile')
    error('MissionLoading:MissingProfile','Select and complete a mission/class loading profile.');
end
profile = competition.LoadingProfile;
name = upper(strip(string(competition.Name)));
switch name
    case "SAE AERO DESIGN"
        key = "SAE_"+string(competition.Class);
        switch lower(string(competition.Class))
            case "regular"
                masses = [vector(competition,"Payload.EmptyBottleMasses_kg"), ...
                    vector(competition,"Payload.FilledBottleMasses_kg")];
            case "micro"
                masses = [scalar(competition,"Payload.InternalPayloadMass_kg"), ...
                    vector(competition,"Payload.DragArticleMasses_kg")];
            case "advanced"
                % Static loading only. No release/capture or scoring physics.
                masses = scalar(competition,"Payload.TotalMass_kg");
            otherwise
                error('MissionLoading:UnsupportedSelection','Select Regular, Advanced or Micro.');
        end
    otherwise
        error('MissionLoading:UnsupportedSelection','This project supports SAE AERO DESIGN only.');
end
if any(~isfinite(masses) | masses<0)
    error('MissionLoading:PayloadInputs','Enter finite, nonnegative masses for every selected payload component.');
end
payloadMass = sum(masses);
if ~isfinite(payloadMass), error('MissionLoading:PayloadInputs','Payload total must be finite.'); end
[aircraft,profile] = resolveAircraftLoading(baseAircraft,payloadMass,profile);
profile.Key = key;
profile.ComponentMasses_kg = masses;
competition.LoadingProfile = profile;
end

function value = scalar(data,path)
value = validationNumeric(data,path);
end
function value = vector(data,path)
value = validationNumeric(data,path,"vector");
value = reshape(value,1,[]);
end
