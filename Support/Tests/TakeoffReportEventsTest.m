classdef TakeoffReportEventsTest < matlab.unittest.TestCase
    % Synthetic reporting checks; no model changes or submission evidence.
    methods (Test)
        function distanceEndsAtHeightCrossingNotConfirmation(testCase)
            [flight,options,context]=TakeoffReportEventsTest.fixture;
            result=analyzeFlightData(flight,options,context);
            testCase.verifyEqual(result.Takeoff.Liftoff.Time_s,1.1,AbsTol=1e-12);
            testCase.verifyEqual(result.Takeoff.HeightCrossingTime_s,1.5,AbsTol=1e-12);
            testCase.verifyEqual(result.Takeoff.ConfirmationTime_s,2,AbsTol=1e-12);
            testCase.verifyEqual(result.Takeoff.DistanceToHeight_m,2,AbsTol=1e-12);
            testCase.verifyEqual(result.Takeoff.GroundRoll_m,2,AbsTol=1e-12);
            testCase.verifyEqual(result.Mission.MeasuredPoints,5);
        end
        function earlyHopDoesNotChangeScoredTakeoff(testCase)
            [flight,options,context]=TakeoffReportEventsTest.fixture;
            flight.AltitudeAGL_m(flight.Time_s>=.6 & flight.Time_s<=.8)=.2;
            result=analyzeFlightData(flight,options,context);
            testCase.verifyEqual(result.Takeoff.Liftoff.Time_s,.6,AbsTol=1e-12);
            testCase.verifyTrue(result.Takeoff.Liftoff.InformationalOnly);
            testCase.verifyEqual(result.Takeoff.Time_s,1.5,AbsTol=1e-12);
            testCase.verifyEqual(result.Takeoff.GroundRoll_m,2,AbsTol=1e-12);
            testCase.verifyEqual(result.Mission.MeasuredPoints,5);
        end
        function positiveHeightAloneDoesNotConfirmTakeoff(testCase)
            [flight,options,context]=TakeoffReportEventsTest.fixture;
            flight.AltitudeAGL_m=.001*double(flight.Time_s>1);
            result=analyzeFlightData(flight,options,context);
            testCase.verifyTrue(result.Takeoff.Liftoff.Detected);
            testCase.verifyFalse(result.Takeoff.Detected);
            testCase.verifyTrue(isnan(result.Takeoff.ConfirmationTime_s));
            testCase.verifyEqual(result.Mission.MeasuredPoints,0);
        end
        function exactZeroDoesNotCountAsLiftoff(testCase)
            [flight,options,context]=TakeoffReportEventsTest.fixture;
            flight.AltitudeAGL_m(:)=0;
            result=analyzeFlightData(flight,options,context);
            testCase.verifyFalse(result.Takeoff.Liftoff.Detected);
            testCase.verifyTrue(isnan(result.Takeoff.Liftoff.Time_s));
        end
        function startsAirborneHasNoInventedZeroCrossing(testCase)
            [flight,options,context]=TakeoffReportEventsTest.fixture;
            flight.AltitudeAGL_m=1+flight.Time_s;
            result=analyzeFlightData(flight,options,context);
            testCase.verifyFalse(result.Takeoff.Liftoff.Detected);
        end
        function groundMotionIsReportedButNeverScoredAsTakeoff(testCase)
            [flight,options,context]=TakeoffReportEventsTest.fixture;
            flight.AltitudeAGL_m(flight.Time_s>0 & flight.Time_s<=1)=1e-9;
            result=analyzeFlightData(flight,options,context);
            text=strjoin(takeoffMeasurementText(result),newline);
            testCase.verifyEqual(result.Takeoff.Liftoff.Time_s,.1,AbsTol=1e-12);
            testCase.verifyEqual(result.Takeoff.Time_s,1.5,AbsTol=1e-12);
            testCase.verifyTrue(contains(text,"ground motion or hops"));
            testCase.verifyTrue(contains(text,"Takeoff distance to 0.5 m AGL"));
        end
        function historicalAnalysisDoesNotAcquireInventedEvents(testCase)
            [flight,options,context]=TakeoffReportEventsTest.fixture;
            result=analyzeFlightData(flight,options,context);
            result.Takeoff=rmfield(result.Takeoff,{'EventsSchemaVersion','Liftoff', ...
                'DistanceToHeight_m','HeightThreshold_m','HeightCrossingTime_s', ...
                'ConfirmationDuration_s','ConfirmationTime_s'});
            text=strjoin(takeoffMeasurementText(result),newline);
            testCase.verifyTrue(contains(text,"no reanalysis performed"));
            testCase.verifyFalse(isfield(result.Takeoff,'Liftoff'));
            testCase.verifyEqual(result.Mission.MeasuredPoints,5);
        end
        function analyzerRegionsKeepTheScoredEndpoint(testCase)
            [flight,options,context]=TakeoffReportEventsTest.fixture;
            result=analyzeFlightData(flight,options,context);
            review=struct('ReviewSchemaVersion',1,'Analysis',result,'FlightData',flight);
            review.Events=table(["Takeoff height crossing (scored endpoint)"; ...
                "Liftoff > 0 m AGL (informational only)";"Takeoff confirmation complete"], ...
                [result.Takeoff.Time_s;result.Takeoff.Liftoff.Time_s;result.Takeoff.ConfirmationTime_s], ...
                repmat("Detected",3,1),'VariableNames',{'Event','Time_s','Status'});
            [events,regions]=saeFlightAnnotations(review);
            testCase.verifyEqual(seconds(events.Properties.RowTimes(events.EventLabels=="Liftoff")),1.5,AbsTol=1e-12);
            testCase.verifyEqual(seconds(events.Properties.RowTimes(events.EventLabels=="InformationalLiftoff")),1.1,AbsTol=1e-12);
            testCase.verifyEqual(seconds(events.Properties.RowTimes(events.EventLabels=="TakeoffConfirmation")),2,AbsTol=1e-12);
            testCase.verifyEqual(regions.Distance_m,2,AbsTol=1e-12);
        end
        function touchdownBeforeLaterClimbDoesNotCrashReporting(testCase)
            [flight,options,context]=TakeoffReportEventsTest.fixture;
            flight.AltitudeAGL_m=interp1([0 .5 1 1.8 2 2.8 3.2 4], ...
                [0 0 1 1 0 0 30 31],flight.Time_s);
            result=analyzeFlightData(flight,options,context);
            testCase.verifyTrue(result.Landing.TouchdownDetected);
            testCase.verifyEqual(result.Mission.Checks.Status(result.Mission.Checks.ID=="CIRCUIT-MIN-ALT"),"NotEvaluated");
            testCase.verifyEqual(result.Mission.Checks.Status(result.Mission.Checks.ID=="CIRCUIT-MAX-ALT"),"NotEvaluated");
            testCase.verifyFalse(result.Mission.Stages.Passed(4));
        end
    end
    methods (Static, Access=private)
        function [flight,options,context]=fixture
            time=(0:.1:4)'; speed=2*double(time>=.5);
            flight=table(time,cumtrapz(time,speed),zeros(size(time)), ...
                max(time-1,0),speed,zeros(size(time)), ...
                'VariableNames',{'Time_s','North_m','East_m','AltitudeAGL_m','GroundSpeed_mps','Yaw_deg'});
            options=defaultFlightAnalysisOptions;
            options.Mission=challengeMissionRules2027("Micro");
            options.Runway.Enabled=true; options.Runway.OriginNorth_m=0;
            options.Runway.OriginEast_m=0; options.Runway.Heading_deg=0;
            options.Runway.StartAlong_m=-7; options.Runway.Length_m=200;
            options.Runway.HalfWidth_m=6;
            context=struct('ModelStartTime_s',0, ...
                'Termination',struct('Status',"ReachedStopTime",'Errors',strings(0,1)));
        end
    end
end
