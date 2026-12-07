function [colNames, rows] = trinoQuery(sql, opts)
%TRINOQUERY - Run one SQL statement on the OpenSky Trino endpoint.
%   [NAMES, ROWS] = TRINOQUERY(SQL) sends one statement to the OpenSky
%   historical database, follows the paging links, and returns the column
%   names and every row. ROWS is a cell column where each element is a row
%   cell, so mixed text and numeric columns survive.
%
%   Authentication is HTTP basic auth through an explicit Authorization
%   header, which this release accepts. The user name and password are read
%   by OPENSKYCREDENTIALS and are never printed.
%
%   Every statement must filter on the partition column, because Trino
%   rejects an unpartitioned query and repeated violations suspend the
%   account. Keep one statement short: the server allows 30 minutes and two
%   concurrent queries, and it asks for batches under five minutes.
%
%   Name-value options:
%     MaxPages   page-following limit, default 400
%     MaxRows    hard row cap, default 8e6
%     Verbose    print page progress, default true
%
%   See also OPENSKYCREDENTIALS, LOADNORMALFLIGHTS.

arguments
    sql (1, 1) string
    opts.MaxPages (1, 1) double = 400
    opts.MaxRows (1, 1) double = 8e6
    opts.Verbose (1, 1) logical = true
end

SERVER = "https://trino.opensky-network.org/v1/statement";
MAX_SECONDS = 180;

cred = openskyCredentials();
httpOpts = matlab.net.http.HTTPOptions( ...
    ConnectTimeout=MAX_SECONDS, ResponseTimeout=MAX_SECONDS);

body = matlab.net.http.MessageBody(sql);
postHeader = makeHeader(cred, true);
getHeader = makeHeader(cred, false);
req = matlab.net.http.RequestMessage( ...
    matlab.net.http.RequestMethod.POST, postHeader, body);
resp = req.send(matlab.net.URI(SERVER), httpOpts);

colNames = strings(1, 0);
rows = cell(0, 1);
nPage = 0;

while true
    nPage = nPage + 1;
    if nPage > opts.MaxPages
        error("trinoQuery:tooManyPages", ...
            "Stopped after %d pages.", opts.MaxPages);
    end
    data = decodePage(resp);
    if isfield(data, "error") && ~isempty(data.error)
        error("trinoQuery:queryError", "%s", string(data.error.message));
    end
    if nPage == 1 && isfield(data, "columns") && ~isempty(data.columns)
        colNames = string({data.columns.name});
    end
    if isfield(data, "data") && ~isempty(data.data)
        rows = [rows; normalizeRows(data.data)];
    end
    if numel(rows) > opts.MaxRows
        error("trinoQuery:tooManyRows", "Row cap %d reached.", opts.MaxRows);
    end
    if opts.Verbose
        fprintf("page %d, rows %d\n", nPage, numel(rows));
    end
    if ~isfield(data, "nextUri") || isempty(data.nextUri)
        break
    end
    nextUri = string(data.nextUri);
    if startsWith(nextUri, "/")
        nextUri = "https://trino.opensky-network.org" + nextUri;
    end
    getReq = matlab.net.http.RequestMessage( ...
        matlab.net.http.RequestMethod.GET, getHeader);
    resp = getReq.send(matlab.net.URI(nextUri), httpOpts);
end
end

function header = makeHeader(cred, withContentType)
%MAKEHEADER - Build the Trino request headers, one scalar name at a time.
header = matlab.net.http.HeaderField("X-Trino-User", cred.user);
header(end + 1) = matlab.net.http.HeaderField("X-Trino-Catalog", "minio");
header(end + 1) = matlab.net.http.HeaderField("X-Trino-Schema", "osky");
header(end + 1) = matlab.net.http.HeaderField("X-Trino-Source", "ai321");
header(end + 1) = matlab.net.http.HeaderField( ...
    "Authorization", "Basic " + cred.token);
if withContentType
    header(end + 1) = matlab.net.http.field.ContentTypeField("text/plain");
end
end

function data = decodePage(resp)
%DECODEPAGE - Return the JSON page, or report a non-JSON failure body.
% The HTTP status is deliberately not converted to a number: the class of
% STATUSCODE differs by release, and Trino always answers with JSON unless
% the request failed before reaching the query engine.
data = resp.Body.Data;
if isempty(data)
    data = struct();
    return
end
if isstruct(data)
    return
end
text = string(data);
text = extractBefore(text + " ", min(200, strlength(text)) + 1);
error("trinoQuery:httpError", "Non-JSON response: %s", text);
end

function out = normalizeRows(data)
if iscell(data)
    out = data(:);
    for k = 1:numel(out)
        if ~iscell(out{k})
            out{k} = num2cell(out{k});
        end
    end
else
    out = cell(size(data, 1), 1);
    for k = 1:size(data, 1)
        out{k} = num2cell(data(k, :));
    end
end
end