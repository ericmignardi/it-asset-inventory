function Invoke-BayviewSnipeApi {
    <#
    .SYNOPSIS
        Sends one request to the Snipe-IT REST API and returns the parsed JSON response.
    .DESCRIPTION
        - Builds the URL from the base URL in config and an API path (e.g. /api/v1/hardware/14).
        - Sends the body as UTF-8 JSON.
        - Snipe-IT sometimes answers HTTP 200 with {"status":"error","messages":...} in the body.
          That is treated as a failure: this function throws with the messages.
        - With -NotFoundAsEmpty, "asset does not exist" (HTTP 404, or HTTP 200 with that error)
          returns $null instead of throwing. Used by the serial lookup, where "not found" is a
          normal answer.
        The headers (which carry the token) are never written to verbose output or errors.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('GET', 'POST', 'PATCH')]
        [string]$Method,

        [Parameter(Mandatory)]
        [string]$BaseUrl,

        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [hashtable]$Headers,

        [hashtable]$Body,

        [switch]$NotFoundAsEmpty
    )

    $uri = $BaseUrl.TrimEnd('/') + $Path

    $request = @{
        Method          = $Method
        Uri             = $uri
        Headers         = $Headers
        ContentType     = 'application/json'
        UseBasicParsing = $true
        ErrorAction     = 'Stop'
    }
    if ($Body) {
        # Send bytes, so names with accents arrive intact (Windows PowerShell 5.1 would
        # otherwise encode a string body as ISO-8859-1).
        $request.Body = [System.Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Depth 5))
    }

    Write-Verbose "$Method $uri"

    try {
        $response = Invoke-RestMethod @request
    }
    catch {
        $statusCode = $null
        if ($_.Exception.Response) { $statusCode = [int]$_.Exception.Response.StatusCode }

        if ($NotFoundAsEmpty -and $statusCode -eq 404) {
            return $null
        }

        $detail = ''
        if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $detail = " Response: $($_.ErrorDetails.Message)" }
        throw "Snipe-IT API $Method $Path failed. $($_.Exception.Message)$detail"
    }

    if ($response.status -eq 'error') {
        # messages is either a sentence or, for validation errors, an object like {"name":["..."]}
        $messages = $response.messages
        if ($messages -isnot [string]) { $messages = $messages | ConvertTo-Json -Depth 5 -Compress }

        if ($NotFoundAsEmpty -and $messages -match 'does not exist|not found') {
            return $null
        }
        throw "Snipe-IT API $Method $Path returned an error: $messages"
    }

    $response
}
