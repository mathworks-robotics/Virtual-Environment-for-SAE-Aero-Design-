classdef SharePointRuntimeClient < handle
    % Anonymous guest session only. No browser/profile cookies or credentials.
    % TLS remains validated; redirects must remain HTTPS on the sharing host.
    properties (Access=private)
        Client
        Handler
        Source
        Location
        Connected = false
    end
    methods
        function obj=SharePointRuntimeClient(source)
            obj.Location=WorkflowSupportInternal.SharePointRuntimeClient.sourceLocation(source);
            obj.Source=source;
            NET.addAssembly('System.Net.Http');
            obj.Handler=System.Net.Http.HttpClientHandler;
            obj.Handler.UseCookies=true;
            obj.Handler.CookieContainer=System.Net.CookieContainer;
            obj.Handler.UseDefaultCredentials=false;
            obj.Handler.AllowAutoRedirect=false;
            obj.Client=System.Net.Http.HttpClient(obj.Handler);
            obj.Client.Timeout=System.TimeSpan.FromSeconds(source.RequestTimeoutSeconds);
        end

        function download(obj,relative,file,expectedBytes,progress)
            if ~obj.Connected
                progress(0);
                welcome=obj.request(obj.Location.SharingUrl,progress);
                welcome.Dispose;
                obj.Connected=true;
            end
            url=WorkflowSupportInternal.SharePointRuntimeClient.fileUrl(obj.Location,relative);
            response=obj.request(url,progress);
            closeResponse=onCleanup(@()response.Dispose);
            media="";
            if ~isempty(response.Content.Headers.ContentType)
                media=lower(string(response.Content.Headers.ContentType.MediaType));
            end
            WorkflowSupportInternal.SharePointRuntimeClient.checkMediaType(relative,media);
            contentLength=response.Content.Headers.ContentLength;
            assert(~contentLength.HasValue || double(contentLength.Value)==expectedBytes, ...
                'FlightHUD:DownloadSize','SharePoint file size does not match the runtime manifest: %s.',relative);
            input=obj.await(response.Content.ReadAsStreamAsync,progress,0);
            closeInput=onCleanup(@()input.Dispose);
            output=System.IO.FileStream(char(file),System.IO.FileMode.CreateNew, ...
                System.IO.FileAccess.Write,System.IO.FileShare.None);
            closeOutput=onCleanup(@()output.Dispose);
            WorkflowSupportInternal.SharePointRuntimeClient.copyStream(input,output, ...
                expectedBytes,obj.Source.ReadBufferBytes,obj.Source.RequestTimeoutSeconds,progress);
        end

        function delete(obj)
            if ~isempty(obj.Client), obj.Client.Dispose; end
            if ~isempty(obj.Handler), obj.Handler.Dispose; end
        end
    end

    methods (Access=private)
        function response=request(obj,url,progress)
            for index=0:obj.Source.MaximumRedirects
                uri=System.Uri(char(url));
                assert(string(uri.Scheme)=="https" && ...
                    strcmpi(string(uri.Host),obj.Location.Host) && uri.Port==443 && ...
                    strlength(string(uri.UserInfo))==0, ...
                    'FlightHUD:DownloadRedirect','Download redirected outside the approved HTTPS sharing host.');
                task=obj.Client.GetAsync(uri,System.Net.Http.HttpCompletionOption.ResponseHeadersRead);
                response=obj.await(task,progress,0);
                code=double(response.StatusCode);
                if code>=200 && code<300, return; end
                if any(code==[301 302 303 307 308]) && ~isempty(response.Headers.Location)
                    next=System.Uri(uri,response.Headers.Location);
                    url=string(next.AbsoluteUri);
                    response.Dispose;
                else
                    response.Dispose;
                    error('FlightHUD:DownloadHTTP', ...
                        'Runtime download failed (HTTP %d). Check the public sharing permissions or retry when online.',code);
                end
            end
            error('FlightHUD:DownloadRedirect','The public sharing link did not resolve within the redirect limit.');
        end

        function value=await(obj,task,progress,received)
            started=tic;
            while ~task.IsCompleted
                progress(received);
                if toc(started)>obj.Source.RequestTimeoutSeconds
                    obj.Client.CancelPendingRequests;
                    error('FlightHUD:DownloadTimeout','The download stopped responding. Retry when the connection is available.');
                end
                pause(0.05);
            end
            progress(received);
            value=task.GetAwaiter().GetResult();
        end
    end

    methods (Static)
        function checkMediaType(relative,media)
            % Vulkan includes JSON payloads. Their manifest size/hash checks
            % distinguish them from an error response returned by the host.
            media=lower(string(media));
            unexpectedJSON=contains(media,'application/json') && ...
                ~endsWith(string(relative),'.json','IgnoreCase',true);
            assert(~any(contains(media,["text/html","text/xml"])) && ~unexpectedJSON, ...
                'FlightHUD:DownloadNotFile', ...
                'SharePoint returned a page instead of a runtime file. Check that the sharing link allows anonymous file downloads.');
        end

        function copyStream(input,output,expectedBytes,bufferBytes,timeoutSeconds,progress)
            % Copy in .NET so each small network read does not wait for a
            % MATLAB polling interval. Retain cancellation, size and idle limits.
            cancellation=System.Threading.CancellationTokenSource;
            cleanup=onCleanup(@()cancellation.Dispose);
            try
                progress(0);
                task=input.CopyToAsync(output,int32(bufferBytes),cancellation.Token);
                previous=0; idle=tic;
                while ~task.IsCompleted
                    received=double(output.Length);
                    assert(received<=expectedBytes,'FlightHUD:DownloadSize', ...
                        'Downloaded file exceeds its manifest size.');
                    if received>previous, previous=received; idle=tic; end
                    assert(toc(idle)<timeoutSeconds,'FlightHUD:DownloadTimeout', ...
                        'The download stopped responding. Retry when the connection is available.');
                    progress(received);
                    pause(0.1);
                end
                task.GetAwaiter().GetResult();
                output.Flush;
                assert(double(output.Length)==expectedBytes,'FlightHUD:DownloadSize', ...
                    'Downloaded file length does not match its runtime manifest.');
                progress(expectedBytes);
            catch exception
                cancellation.Cancel;
                rethrow(exception);
            end
        end

        function location=sourceLocation(source)
            assert(source.SchemaVersion==1 && string(source.Provider)=="SharePointFolder", ...
                'FlightHUD:DownloadSource','Unsupported runtime download source.');
            uri=System.Uri(char(source.SharingUrl));
            assert(string(uri.Scheme)=="https" && uri.Port==443 && ...
                endsWith(lower(string(uri.Host)),'.sharepoint.com') && ...
                strlength(string(uri.UserInfo))==0, ...
                'FlightHUD:DownloadSource','Use the approved HTTPS SharePoint sharing link.');
            match=regexp(char(uri.Query),'[?&]id=([^&]+)','tokens','once');
            assert(~isempty(match),'FlightHUD:DownloadSource','The sharing link must identify the runtime folder.');
            folder=string(System.Uri.UnescapeDataString(match{1}));
            site=regexp(char(folder),'^(/personal/[^/]+|/sites/[^/]+)/','tokens','once');
            assert(~isempty(site) && ~any(ismember(split(folder,'/'),[".",".."])) && ...
                ~contains(folder,["\",":","?"]) && endsWith(folder,'/UEVisualization'), ...
                'FlightHUD:DownloadSource','The sharing link must identify the UEVisualization folder.');
            validateattributes(source.RequestTimeoutSeconds,{'double'},{'scalar','finite','positive'});
            validateattributes(source.ReadBufferBytes,{'double'},{'scalar','integer','>=',4096,'<=',8*1024*1024});
            validateattributes(source.MaximumRedirects,{'double'},{'scalar','integer','>=',1,'<=',20});
            location=struct('SharingUrl',string(source.SharingUrl),'Host',string(uri.Host), ...
                'Folder',folder,'DownloadEndpoint',"https://"+string(uri.Host)+string(site{1})+ ...
                "/_layouts/15/download.aspx?SourceUrl=");
        end

        function url=fileUrl(location,relative)
            relative=string(relative);
            assert(isscalar(relative) && strlength(relative)>0 && ...
                ~startsWith(relative,'/') && ~contains(relative,["\",":","?","#"]) && ...
                ~any(ismember(split(relative,'/'),["",".",".."])) , ...
                'FlightHUD:DownloadPath','Use a manifest-relative runtime file path.');
            url=location.DownloadEndpoint+string(System.Uri.EscapeDataString(char(location.Folder+"/"+relative)));
        end
    end
end
