classdef FlightRenderProfileTest < matlab.unittest.TestCase
    % Viewer choices must not become arbitrary launch commands or timing edits.
    properties (TestParameter)
        Quality = {'Lightweight','Balanced','High'}
        InvalidQuality = {'Cinematic','low','Lightweight,t.MaxFPS 10',''}
        FrameRate = {'15 FPS','20 FPS','25 FPS','30 FPS','50 FPS'}
    end
    methods (Test)
        function lightweightHasSmallerPixelBudget(testCase)
            low = flightRenderProfile('Lightweight');
            high = flightRenderProfile('High');
            % Compare 3D pixel budgets for the same viewer window.
            testCase.verifyLessThan((low.RenderScalePercent/100)^2, ...
                (high.RenderScalePercent/100)^2);
            testCase.verifyEqual(low.EngineQuality,"low");
        end
        function overridesRemainIndependent(testCase,Quality)
            selected = flightRenderProfile(Quality,'50%','25 FPS');
            preset = flightRenderProfile(Quality);
            testCase.verifyEqual(selected.RenderScalePercent,50);
            testCase.verifyEqual(selected.FrameRate,25);
            testCase.verifyEqual(selected.EngineQuality,preset.EngineQuality);
        end
        function presetRestoresItsOwnDefaults(testCase)
            flightRenderProfile('Lightweight','100%','Every update');
            testCase.verifyEqual(flightRenderProfile,flightRenderProfile('Lightweight','Preset','Preset'));
        end
        function rejectsUnsupportedQuality(testCase,InvalidQuality)
            testCase.verifyError(@() flightRenderProfile(InvalidQuality),'FlightRendering:Quality');
        end
        function windowSizeDoesNotBelongToPreset(testCase,Quality)
            testCase.verifyFalse(isfield(flightRenderProfile(Quality),'WindowSize'));
        end
        function rejectsRenderScaleCommands(testCase)
            testCase.verifyError(@() flightRenderProfile('High','75,t.MaxFPS 10'), ...
                'FlightRendering:RenderScale');
        end
        function frameRateIsIndependentOfQuality(testCase,Quality,FrameRate)
            selected = flightRenderProfile(Quality,'Preset',FrameRate);
            preset = flightRenderProfile(Quality);
            testCase.verifyEqual(selected.FrameRate,sscanf(FrameRate,'%d',1));
            testCase.verifyEqual(selected.EngineQuality,preset.EngineQuality);
            testCase.verifyEqual(selected.RenderScalePercent,preset.RenderScalePercent);
        end
        function everyUpdateDoesNotLimitDrawing(testCase)
            selected = flightRenderProfile('Lightweight','Preset','Every update');
            testCase.verifyEqual(selected.FrameRate,0);
        end
        function rejectsUnlistedFrameRate(testCase)
            testCase.verifyError(@() flightRenderProfile('High','Preset','60 FPS'), ...
                'FlightRendering:FrameRate');
        end
    end
end
