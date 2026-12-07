function cred = openskyCredentials()
%OPENSKYCREDENTIALS - Load the OpenSky user name and password locally.
%   CRED = OPENSKYCREDENTIALS() reads a JSON file holding the fields
%   "user" and "password" and returns a struct with the user name, the
%   password held in memory, the base64 authorization token, the file
%   path, and the password length. No field is ever printed or logged.
%
%   The file path comes from the environment variable OPENSKY_CREDENTIALS.
%   When that variable is empty, the loader tries the MATLAB Drive root
%   (USERPATH) and then the folder that holds this function. Keep the file
%   outside version control: .gitignore already excludes that file name.
%
%   Example JSON content:
%     {"user": "your-opensky-login", "password": "your-password"}
%
%   See also TRINOQUERY.

path = string(getenv("OPENSKY_CREDENTIALS"));
if strlength(path) == 0
    name = "opensky_credentials.json";
    here = string(fileparts(mfilename("fullpath")));
    tries = [fullfile(string(userpath), name); fullfile(here, name)];
    path = "";
    for k = 1:numel(tries)
        if isfile(tries(k))
            path = tries(k);
            break
        end
    end
    if strlength(path) == 0
        error("openskyCredentials:missingFile", ...
            "Credential file not found. Looked in: %s", ...
            strjoin(tries, " | "));
    end
end
if ~isfile(path)
    error("openskyCredentials:missingFile", ...
        "Credential file not found: %s", path);
end

raw = jsondecode(fileread(path));
need = ["user", "password"];
for k = 1:numel(need)
    if ~isfield(raw, need(k)) || strlength(string(raw.(need(k)))) == 0
        error("openskyCredentials:missingField", ...
            "Credential file lacks a non-empty %s field.", need(k));
    end
end

user = lower(string(raw.user));
secret = string(raw.password);
payload = unicode2native(char(user + ":" + secret), "UTF-8");
cred.user = user;
cred.secret = secret;
cred.path = path;
cred.token = string(matlab.net.base64encode(payload));
cred.secretLength = strlength(secret);
if strlength(cred.token) == 0
    error("openskyCredentials:emptyToken", "Authorization token is empty.");
end
end