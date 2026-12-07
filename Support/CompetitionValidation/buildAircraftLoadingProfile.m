function profile = buildAircraftLoadingProfile(mode,cgText,inertiaText)
%buildAircraftLoadingProfile - Prepare the selected loading inputs
%   PROFILE = buildAircraftLoadingProfile(MODE) retains the selected mode.
%
%   PROFILE = buildAircraftLoadingProfile(MODE,cgText,inertiaText) parses CG
%   and inertia only for "Team supplied". Missing values remain missing;
%   loading validation owns all physical and mode checks.
%
%   See also parseValidationNumericInput, resolveMissionLoading

profile=struct('Mode',mode);
if mode=="Team supplied" && nargin>1
    profile.CGBody_m=parseValidationNumericInput(cgText);
    profile.Inertia_kgm2=parseValidationNumericInput(inertiaText);
end
end
