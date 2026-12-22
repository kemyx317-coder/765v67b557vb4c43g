# Builds and tests the library, then commits what changed to the GitHub repo the panels load from.
# Needs the GitHub CLI signed in as the repo owner (gh auth login). Git itself is not needed.
#   publish.ps1 -DryRun                      shows what would be uploaded
#   publish.ps1 -Message "what changed"      publishes
#   publish.ps1 -PreviewBranch preview/ui-2.5.4   stages without updating main
param(
	[string]$Message,
	[switch]$DryRun,
	[ValidatePattern('^preview/[a-z0-9][a-z0-9.-]*$')]
	[string]$PreviewBranch
)
$ErrorActionPreference = 'Stop'
$d = Split-Path $PSScriptRoot
$owner = 'kemyx317-coder'
$repo = "$owner/765v67b557vb4c43g"
$branch = 'main'
$utf8 = New-Object Text.UTF8Encoding $false

& powershell -NoProfile -ExecutionPolicy Bypass -File "$d\build.ps1"
if ($LASTEXITCODE -ne 0) { throw 'build failed; nothing was uploaded' }

# repo path -> local file: everything in this folder that belongs in the repo
$files = [ordered]@{}
foreach ($name in '.gitignore', 'ExorionUI.luau', 'README.md', 'AGENTS.md', 'build.ps1', 'selene.toml', 'stylua.toml') { if (Test-Path "$d\$name") { $files[$name] = "$d\$name" } }
foreach ($folder in 'src', 'tests', 'examples', 'docs', 'assets', 'tools') {
	Get-ChildItem "$d\$folder" -Recurse -File | Where-Object { $_.FullName -notmatch '__pycache__' } | Sort-Object FullName | ForEach-Object { $files[$_.FullName.Substring($d.Length + 1).Replace('\', '/')] = $_.FullName }
}

# text goes up with LF line ends, pictures and sounds byte for byte
function textBytes($path) {
	if ($path -match '\.(luau|md|ps1|toml|py|html|json|txt|gitignore)$') { return , $utf8.GetBytes([IO.File]::ReadAllText($path).Replace("`r`n", "`n")) }
	, [IO.File]::ReadAllBytes($path)
}
function blobSha([byte[]]$bytes) {
	$all = [byte[]]($utf8.GetBytes("blob $($bytes.Length)`0") + $bytes)
	([BitConverter]::ToString([Security.Cryptography.SHA1]::Create().ComputeHash($all)) -replace '-', '').ToLower()
}
function version($text) { [version][regex]::Match($text, 'Exorion\.Version = "([\d.]+)"').Groups[1].Value }

# use the owner's sign-in for this run only, without switching the active gh account
$previousToken = $env:GH_TOKEN
$env:GH_TOKEN = gh auth token --user $owner
if ($LASTEXITCODE -ne 0 -or -not $env:GH_TOKEN) { $env:GH_TOKEN = $previousToken; throw "gh is not signed in as $owner" }
try {
	function api([string]$path, $body, [string]$method = 'POST') {
		if ($null -eq $body) {
			$reply = gh api "repos/$repo/$path"
		} else {
			$temp = [IO.Path]::GetTempFileName()
			[IO.File]::WriteAllText($temp, (ConvertTo-Json $body -Depth 6 -Compress), $utf8)
			try { $reply = gh api "repos/$repo/$path" --method $method --input $temp } finally { Remove-Item $temp }
		}
		if ($LASTEXITCODE -ne 0) { throw "GitHub request failed: $path" }
		$reply | ConvertFrom-Json
	}

	$head = (api "git/ref/heads/$branch").object.sha
	$base = (api "git/commits/$head").tree.sha
	$remote = @{}
	foreach ($entry in (api "git/trees/${base}?recursive=1").tree) { if ($entry.type -eq 'blob') { $remote[$entry.path] = $entry.sha } }

	$changed = @($files.Keys | Where-Object { (blobSha (textBytes $files[$_])) -ne $remote[$_] })
	$gone = @($remote.Keys | Where-Object { -not $files.Contains($_) } | Sort-Object)
	if (-not $changed -and -not $gone) { 'nothing to publish: the repo is up to date'; return }

	$new = version ([IO.File]::ReadAllText($files['ExorionUI.luau']))
	if ($changed -contains 'ExorionUI.luau') {
		$blob = api "git/blobs/$($remote['ExorionUI.luau'])"
		$old = version ($utf8.GetString([Convert]::FromBase64String($blob.content)))
		if ($new -le $old) { throw "raise Exorion.Version in src\80_library.luau: the repo has $old, this build is $new" }
		"version $old -> $new"
	}
	'changed:'
	$changed | ForEach-Object { "  $_" }
	if ($gone) { 'removed:'; $gone | ForEach-Object { "  $_" } }
	if ($DryRun) { 'dry run: nothing was uploaded'; return }
	if (-not $Message) { $Message = "Exorion UI $new" }

	$entries = @(foreach ($path in $changed) {
			$sha = (api 'git/blobs' @{ content = [Convert]::ToBase64String((textBytes $files[$path])); encoding = 'base64' }).sha
			@{ path = $path; mode = '100644'; type = 'blob'; sha = $sha }
		}
		foreach ($path in $gone) { @{ path = $path; mode = '100644'; type = 'blob'; sha = $null } })
	$tree = (api 'git/trees' @{ base_tree = $base; tree = $entries }).sha
	$last = (api "git/commits/$head").author
	$commit = (api 'git/commits' @{ message = $Message; tree = $tree; parents = @($head); author = @{ name = $last.name; email = $last.email } }).sha
	if ($PreviewBranch) {
		# Create only; an existing preview is never overwritten.
		$null = api 'git/refs' @{ ref = "refs/heads/$PreviewBranch"; sha = $commit }
		"staged $new as commit $($commit.Substring(0, 7)) on $PreviewBranch; $branch unchanged"
		"https://github.com/$repo/tree/$PreviewBranch"
		return
	}
	# not forced: this fails if someone else committed in the meantime
	$null = api "git/refs/heads/$branch" @{ sha = $commit; force = $false } 'PATCH'

	"published $new as commit $($commit.Substring(0, 7))"
	"https://raw.githubusercontent.com/$repo/$branch/ExorionUI.luau"
} finally {
	$env:GH_TOKEN = $previousToken
}
