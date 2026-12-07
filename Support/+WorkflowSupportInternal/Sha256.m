classdef Sha256 < handle
    % Incremental SHA-256 of exact bytes; keeps existing fingerprint encoding.
    properties (Access=private)
        Engine
        WindowsBackend
    end
    methods
        function obj=Sha256
            obj.WindowsBackend=ispc;
            if obj.WindowsBackend
                obj.Engine=System.Security.Cryptography.IncrementalHash.CreateHash( ...
                    System.Security.Cryptography.HashAlgorithmName.SHA256);
            else
                obj.Engine=java.security.MessageDigest.getInstance('SHA-256');
            end
        end
        function update(obj,bytes)
            assert(isa(bytes,'uint8'),'WorkflowRuntime:HashBytes','Hash input must contain uint8 bytes.');
            if isempty(bytes), return; end
            if obj.WindowsBackend, obj.Engine.AppendData(bytes(:));
            else, obj.Engine.update(bytes); end
        end
        function bytes=digest(obj)
            if obj.WindowsBackend, bytes=uint8(obj.Engine.GetHashAndReset);
            else, bytes=typecast(obj.Engine.digest(),'uint8'); end
        end
        function delete(obj)
            if obj.WindowsBackend && ~isempty(obj.Engine), obj.Engine.Dispose; end
        end
    end
end
