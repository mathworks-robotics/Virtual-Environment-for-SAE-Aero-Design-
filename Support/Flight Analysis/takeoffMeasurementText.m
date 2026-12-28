function lines=takeoffMeasurementText(analysis)
%TAKEOFFMEASUREMENTTEXT Distinguish informational liftoff and scored takeoff.
% Uses stored analysis only; never recalculates or rewrites historical results.
takeoff=analysis.Takeoff;
threshold=analysis.Mission.Rules.Takeoff.AltitudeAGL_m;
if isfield(takeoff,'HeightThreshold_m'), threshold=takeoff.HeightThreshold_m; end
lines=["TAKEOFF AND LIFTOFF"; ...
    compose("Takeoff distance to %g m AGL (scored): %.3f m", ...
        threshold,takeoff.GroundRoll_m); ...
    compose("Distance endpoint: first qualifying height crossing at %.2f s, not the end of the confirmation dwell.",takeoff.Time_s)];
if isfield(takeoff,'EventsSchemaVersion')
    lines(end+1,1)=compose("Takeoff confirmation: %.2f s at or above the height threshold; confirmed at %.2f s.", ...
        takeoff.ConfirmationDuration_s,takeoff.ConfirmationTime_s);
    if takeoff.Liftoff.Detected
        lines(end+1,1)=compose("Liftoff (altitude > 0 m AGL, informational only): %.2f s; altitude %.6g m; distance from log start %.3f m.", ...
            takeoff.Liftoff.Time_s,takeoff.Liftoff.AltitudeAGL_m,takeoff.Liftoff.DistanceFromLogStart_m);
    else
        lines(end+1,1)="Liftoff (> 0 m AGL, informational only): no upward zero-height crossing observed.";
    end
else
    lines(end+1,1)="Liftoff and confirmation timestamps: not stored in this historical analysis; no reanalysis performed.";
end
lines(end+1,1)="A strict zero-height crossing can include ground motion or hops. It is not wheel-contact evidence and does not change scoring.";
lines=replace(lines,"NaN","unavailable");
end
