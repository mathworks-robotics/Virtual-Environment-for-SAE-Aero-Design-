classdef FlightHudEnvironmentTest < matlab.unittest.TestCase
    methods (Test)
        function nameRoundTrip(testCase)
            bytes=encodeHudEnvironmentName("Custom test airfield");
            testCase.verifySize(bytes,[1 128]);
            testCase.verifyClass(bytes,'uint8');
            testCase.verifyEqual(string(native2unicode(bytes(bytes~=0),'UTF-8')),"Custom test airfield");
        end
        function emptyNameRejected(testCase)
            testCase.verifyError(@()encodeHudEnvironmentName(" "),'FlightHUD:EnvironmentName');
        end
        function longNameRejected(testCase)
            testCase.verifyError(@()encodeHudEnvironmentName(string(repmat('a',1,129))), ...
                'FlightHUD:EnvironmentNameLength');
        end
        function unicodeNameRoundTrip(testCase)
            name="Airfield "+string(char([233 241 937]));
            bytes=encodeHudEnvironmentName(name);
            testCase.verifyEqual(string(native2unicode(bytes(bytes~=0),'UTF-8')),name);
        end
        function windIsNotAirspeed(testCase)
            encoder=FlightHudEnvironmentPacketEncoder;
            testCase.addTeardown(@()release(encoder));
            bytes=encodeHudEnvironmentName("Sea Level Standard");
            [core,map]=encoder(0,15,[0 0 0],50,0,0,0,[0 0 2],[15 0 -1],0,bytes);
            testCase.verifySize(core,[1 12]);
            testCase.verifySize(map,[1 175]);
            testCase.verifyEqual(core(6),15,AbsTol=1e-12);
            testCase.verifyEqual(map(47),0,AbsTol=1e-12);
            testCase.verifyEqual(map(48:end),double(bytes));
            testCase.verifyEqual(map(1),3);
            testCase.verifyEqual(map(46),1,AbsTol=1e-12);
        end
        function nonzeroWindAndNameAreExplicit(testCase)
            encoder=FlightHudEnvironmentPacketEncoder;
            testCase.addTeardown(@()release(encoder));
            bytes=encodeHudEnvironmentName("Custom crosswind");
            [~,map]=encoder(0,20,[0 0 0],50,0,0,0,[0 0 2],[18 0 0],5,bytes);
            testCase.verifyEqual(map(47),5,AbsTol=1e-12);
            testCase.verifyEqual(map(48:end),double(bytes));
        end
        function invalidWindIsNotInvented(testCase)
            encoder=FlightHudEnvironmentPacketEncoder;
            testCase.addTeardown(@()release(encoder));
            [core,map]=encoder(0,15,[0 0 0],50,0,0,0,[0 0 2],[15 0 0],NaN, ...
                encodeHudEnvironmentName("Known environment"));
            testCase.verifyEqual(core(5),1);
            testCase.verifyTrue(isnan(map(47)));
        end
    end
end
