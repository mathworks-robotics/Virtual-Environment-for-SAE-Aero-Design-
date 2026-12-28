function fig=plotPostFlightResults(review,options)
%PLOTPOSTFLIGHTRESULTS Direct student figures; MATLAB only, no UAV app needed.
% fig=plotPostFlightResults(readPostFlightResults(...)) shows the recorded
% trajectory/runway, AGL altitude, ground speed and 0-360 degree heading.
% No files, workspace parameters or flight records are changed.
arguments
    review (1,1) struct
    options.Visible (1,1) string {mustBeMember(options.Visible,["on","off"])} = "on"
end
assert(isfield(review,'ReviewSchemaVersion') && review.ReviewSchemaVersion==1, ...
    'PostFlight:InvalidReview','Use readPostFlightResults first.');
flight=review.FlightData;
assert(~isempty(flight),'PostFlight:NoTelemetry','No recorded telemetry is available to plot.');
fig=figure('Name','Flight Performance Review','NumberTitle','off','Visible',options.Visible, ...
    'Position',[100 100 1100 720]);
layout=tiledlayout(fig,2,2,'TileSpacing','compact','Padding','compact');
title(layout,"Recorded flight: "+review.Source.RunID,'Interpreter','none');
subtitle(layout,flightEnvironmentSummary(review.Configuration),'Interpreter','none','FontSize',10);
map=nexttile(layout);
plot(map,flight.East_m,flight.North_m,'LineWidth',1.2,'DisplayName','Flight path');
hold(map,'on');
runway=review.Configuration.AnalysisOptions.Runway;
if runway.Enabled && all(isfinite([runway.OriginNorth_m runway.OriginEast_m]))
    station=0; if isfield(runway,'StartAlong_m'), station=runway.StartAlong_m; end
    bounds=[station station+runway.Length_m station+runway.Length_m station station; ...
        -runway.HalfWidth_m -runway.HalfWidth_m runway.HalfWidth_m runway.HalfWidth_m -runway.HalfWidth_m];
    rotation=[cosd(runway.Heading_deg) -sind(runway.Heading_deg);sind(runway.Heading_deg) cosd(runway.Heading_deg)];
    points=rotation*bounds+[runway.OriginNorth_m;runway.OriginEast_m];
    plot(map,points(2,:),points(1,:),'k-','DisplayName','Runway');
    plot(map,runway.OriginEast_m,runway.OriginNorth_m,'ks','DisplayName','Runway-start origin');
end
if isfield(review.Analysis,'Mission')
    turns=review.Analysis.Mission.Turns;
    plot(map,turns.East_m,turns.North_m,'o','DisplayName','Turn onset');
    for k=1:height(turns), text(map,turns.East_m(k),turns.North_m(k),"  "+k); end
end
axis(map,'equal'); grid(map,'on'); xlabel(map,'East (m)'); ylabel(map,'North (m)');
title(map,'Trajectory and runway'); legend(map,'Location','best');
alt=nexttile(layout); plot(alt,flight.Time_s,flight.AltitudeAGL_m,'LineWidth',1.2);
title(alt,'Altitude above ground'); xlabel(alt,'Time (s)'); ylabel(alt,'Altitude AGL (m)'); grid(alt,'on');
if isfield(review.Analysis,'Mission')
    band=review.Analysis.Mission.Rules.Circuit.CruiseBandAGL_m;
    yline(alt,band,'--','Cruise band');
end
speed=nexttile(layout); plot(speed,flight.Time_s,flight.GroundSpeed_mps,'LineWidth',1.2);
title(speed,'Horizontal ground speed'); xlabel(speed,'Time (s)'); ylabel(speed,'Speed (m/s)'); grid(speed,'on');
heading=nexttile(layout);
[headingTime,yaw]=recordedYaw(review);
if ~isempty(yaw)
    yaw=wrapFlightHeadingDegrees(yaw);
    % Break the drawn line at the angle seam, without changing recorded data.
    yaw([false;abs(diff(yaw))>180])=NaN;
    plot(heading,headingTime,yaw,'LineWidth',1.2);
else
    text(heading,0.5,0.5,'No usable recorded aircraft yaw','Units','normalized','HorizontalAlignment','center');
end
title(heading,'Aircraft heading (0 = 360 deg)'); xlabel(heading,'Time (s)'); ylabel(heading,'Heading (deg)'); grid(heading,'on');
ylim(heading,[0 360]); yticks(heading,0:60:360);
linkaxes([alt speed heading],'x');
end

function [time,yaw]=recordedYaw(review)
time=[]; yaw=[];
if ismember('Yaw_deg',review.FlightData.Properties.VariableNames)
    time=review.FlightData.Time_s; yaw=review.FlightData.Yaw_deg;
    return
end
% Historical canonical tables may lack yaw even though native state signals
% retain it. Use only unambiguous, unit-qualified data; never infer from track.
if ~isfield(review,'Signals') || isempty(review.Signals), return; end
names=legacyFlightSignalName(string({review.Signals.Name}));
match=find(names=="ACStates.Euler_angles" | names=="ACStates.Euler_angles(3)");
if numel(match)~=1, return; end
signal=review.Signals(match); count=numel(signal.Time_s);
if count<2 || any(~isfinite(signal.Time_s)) || any(diff(signal.Time_s)<=0), return; end
values=signal.Data;
if size(values,1)==count
    values=reshape(values,count,[]);
elseif size(values,ndims(values))==count
    values=reshape(permute(values,[ndims(values),1:ndims(values)-1]),count,[]);
else
    return
end
component=3; if endsWith(names(match),"(3)"), component=1; end
if size(values,2)<component || any(~isfinite(values),'all'), return; end
unit=string(signal.Units);
if ~any(unit==["","rad","deg"]), return; end
yaw=values(:,component);
if unit~="deg", yaw=rad2deg(yaw); end
time=signal.Time_s;
end
