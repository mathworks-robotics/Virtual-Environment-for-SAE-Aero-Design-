function results = verifyThrottleActuator(harnessModel)
%VERIFYTHROTTLEACTUATOR Targeted simulation assertions for the actual subsystem.
% Supply an open, disposable harness: scalar root Inport -> a COPY of
% FlightSimualtion's Throttle_Actuator -> scalar root Outport. No callbacks,
% aircraft model, submission capture or extra production logging are needed.
% Uses base Simulink only (Simulink Test is not required).
arguments
    harnessModel (1,1) string
end
assert(bdIsLoaded(harnessModel),'ActuatorTest:Harness','Open the isolated subsystem harness first.');
checks = ["Step time constant";"Continuous decay to zero";"Restart from retained state"; ...
    "Percent saturation";"Legacy cutoff flag does not reset";"Configurable time constant"; ...
    "Production 0.02 s step"];
for k=1:numel(checks)
    data=defaultActuatorData;
    t=(0:0.001:0.5)';
    u=100*ones(size(t));
    switch k
        case {2,3,5}
            u(t>=0.2)=0;
            if k==3, u(t>=0.3)=100; end
            if k==5, data.Throttle.ImmediateZeroCommand=true; end
        case 4
            u(:)=150; u(t>=0.3)=-10;
        case 6
            data.Throttle.TimeConstant_s=0.1;
    end
    command=timeseries(u,t);
    command=setinterpmethod(command,'zoh');
    input=Simulink.SimulationData.Dataset;
    input=input.addElement(command,'Command_pct');
    in=Simulink.SimulationInput(harnessModel);
    in=in.setVariable('actuatorData',data);
    in=in.setExternalInput(input);
    in=in.setModelParameter('StopTime','0.5','Solver','ode4', ...
        'SolverType','Fixed-step','FixedStep','0.001', ...
        'SaveOutput','on','OutputSaveName','yout','SaveFormat','Dataset');
    if k==7, in=in.setModelParameter('FixedStep','0.02'); end
    out=sim(in);
    measured=out.yout{1}.Values;
    y=reshape(measured.Data,[],1);
    tt=measured.Time;
    switch k
        case {1,6,7}
            expected=100*(1-exp(-tt/data.Throttle.TimeConstant_s));
            assert(max(abs(y-expected))<0.05,'ActuatorTest:Step','Step response differs from the configured first-order lag.');
        case {2,5}
            start=find(tt>=0.2,1);
            expected=y(start)*exp(-(tt(start:end)-tt(start))/data.Throttle.TimeConstant_s);
            assert(y(start)>90,'ActuatorTest:Decay','Zero command unexpectedly reset the lag.');
            assert(max(abs(y(start:end)-expected))<0.4,'ActuatorTest:Decay','Zero command did not decay as a first-order response.');
        case 3
            start=find(tt>=0.3,1);
            assert(y(start)>5 && y(start)<25,'ActuatorTest:Restart','Lag state should decay, not reset, before restart.');
            expected=100+(y(start)-100)*exp(-(tt(start:end)-tt(start))/data.Throttle.TimeConstant_s);
            assert(max(abs(y(start:end)-expected))<0.4,'ActuatorTest:Restart','Restart did not continue from the retained state.');
        case 4
            assert(all(y>=0 & y<=100),'ActuatorTest:Saturation','Throttle escaped its percent bounds.');
            start=find(tt>=0.3,1);
            expected=y(start)*exp(-(tt(start:end)-tt(start))/data.Throttle.TimeConstant_s);
            assert(max(abs(y(start:end)-expected))<0.4,'ActuatorTest:Negative','Negative input must clamp to zero before the lag.');
    end
end
results=table(checks,true(size(checks)),'VariableNames',{'Check','Passed'});
end
