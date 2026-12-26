# Game Engine Checker Reforged
# Playnite Script Extension to detect and tag PC game engines via PCGamingWiki MediaWiki 50-title batch API.
# Maintained by gOOvER (NiteForge) - originally created by darklinkpower (MIT License).

function GetMainMenuItems
{
    param($getMainMenuItemsArgs)

    $itemAll = New-Object Playnite.SDK.Plugins.ScriptMainMenuItem
    $itemAll.Description = "Check All Games in Library (Batch)"
    $itemAll.FunctionName = "Add-EngineTagAll"
    $itemAll.MenuSection = "@Game Engine Checker Reforged"

    $itemSel = New-Object Playnite.SDK.Plugins.ScriptMainMenuItem
    $itemSel.Description = [Playnite.SDK.ResourceProvider]::GetString("LOCGame_Engine_Checker_MenuItemAddTagSelectedGamesDescription")
    if ([string]::IsNullOrWhiteSpace($itemSel.Description)) { $itemSel.Description = "Check Selected Games" }
    $itemSel.FunctionName = "Add-EngineTagSelected"
    $itemSel.MenuSection = "@Game Engine Checker Reforged"

    return @($itemAll, $itemSel)
}

function GetGameMenuItems
{
    param($getGameMenuItemsArgs)

    $itemSel = New-Object Playnite.SDK.Plugins.ScriptGameMenuItem
    $itemSel.Description = [Playnite.SDK.ResourceProvider]::GetString("LOCGame_Engine_Checker_MenuItemAddTagSelectedGamesDescription")
    if ([string]::IsNullOrWhiteSpace($itemSel.Description)) { $itemSel.Description = "Check Selected Games" }
    $itemSel.FunctionName = "Add-EngineTagSelected"
    $itemSel.MenuSection = "Game Engine Checker Reforged"

    return $itemSel
}

function Test-IsPcGame
{
    param([object]$Game)

    if ($null -eq $Game.Platforms -or $Game.Platforms.Count -eq 0) { return $false }
    foreach ($platform in $Game.Platforms)
    {
        if ($platform.Name -eq "PC (Windows)" -or $platform.Name -eq "PC") { return $true }
        if ($platform.SpecificationId -eq "pc_windows") { return $true }
    }
    return $false
}

function Add-EngineTagAll
{
    param($scriptActionArgs)
    Invoke-EngineCheckBatch -Games @($PlayniteApi.Database.Games)
}

function Add-EngineTagSelected
{
    param($scriptActionArgs)
    Invoke-EngineCheckBatch -Games @($PlayniteApi.MainView.SelectedGames)
}

function Invoke-EngineCheckBatch
{
    param([object[]]$Games)

    $extensionName = "Game Engine Checker Reforged"
    if (-not $Games -or $Games.Count -eq 0)
    {
        $PlayniteApi.Dialogs.ShowMessage("No games found to check.", $extensionName)
        return
    }

    # Pre-filter to PC games that do not yet have an [Engine] tag
    $targets = New-Object 'System.Collections.Generic.List[object]'
    $skippedNonPc = 0
    $skippedAlreadyTagged = 0

    foreach ($game in $Games)
    {
        if (-not (Test-IsPcGame -Game $game))
        {
            $skippedNonPc++
            continue
        }

        $hasEngineTag = $false
        if ($null -ne $game.Tags)
        {
            foreach ($tag in $game.Tags)
            {
                if ($tag.Name -and $tag.Name.StartsWith("[Engine]", [System.StringComparison]::OrdinalIgnoreCase))
                {
                    $hasEngineTag = $true
                    break
                }
            }
        }

        if ($hasEngineTag)
        {
            $skippedAlreadyTagged++
            continue
        }

        if (-not [string]::IsNullOrWhiteSpace($game.Name))
        {
            $targets.Add($game)
        }
    }

    if ($targets.Count -eq 0)
    {
        $PlayniteApi.Dialogs.ShowMessage(
            "No untagged PC games to check.`nSkipped (already tagged): $skippedAlreadyTagged`nSkipped (non-PC): $skippedNonPc",
            $extensionName
        )
        return
    }

    $counterAdded = 0
    $notFoundCount = 0
    $errorCount = 0
    $cancelled = $false

    $progressOptions = New-Object Playnite.SDK.GlobalProgressOptions("$extensionName - Batch checking $($targets.Count) PC games...", $true)
    $progressOptions.IsIndeterminate = $false

    $PlayniteApi.Dialogs.ActivateGlobalProgress([System.Action[Playnite.SDK.GlobalProgressActionArgs]]{
        param($progress)

        $batchSize = 50
        $totalBatches = [math]::Ceiling($targets.Count / [double]$batchSize)
        $progress.ProgressMaxValue = $targets.Count
        $progress.CurrentProgressValue = 0

        $webClient = New-Object System.Net.WebClient
        $webClient.Encoding = [System.Text.Encoding]::UTF8
        $webClient.Headers.Add("User-Agent", "GameEngineCheckerReforged/3.2 (Playnite; +https://github.com/NiteForge/GameEngineChecker)")

        $engineRegex = [regex]'\{\{\s*Infobox game/row/engine\s*\|\s*([^|}\r\n]+)'

        $buffered = $PlayniteApi.Database.BufferedUpdate()
        try
        {
            for ($offset = 0; $offset -lt $targets.Count; $offset += $batchSize)
            {
                if ($progress.CancelToken.IsCancellationRequested)
                {
                    $cancelled = $true
                    break
                }

                $batchNum = [int]($offset / $batchSize) + 1
                $end = [math]::Min($offset + $batchSize, $targets.Count)
                $chunk = New-Object 'System.Collections.Generic.List[object]'
                $titleList = New-Object 'System.Collections.Generic.List[string]'

                for ($i = $offset; $i -lt $end; $i++)
                {
                    $g = $targets[$i]
                    $chunk.Add($g)
                    # MediaWiki titles cannot contain '|' or '#'
                    $cleanTitle = ($g.Name.Trim() -replace '[|#]', ' ').Trim()
                    if (-not [string]::IsNullOrWhiteSpace($cleanTitle))
                    {
                        $titleList.Add($cleanTitle)
                    }
                }

                $progress.Text = "$extensionName - Batch $batchNum/$totalBatches ($($progress.CurrentProgressValue)/$($targets.Count))..."

                if ($titleList.Count -gt 0)
                {
                    $titlesParam = [System.Uri]::EscapeDataString(($titleList -join "|"))
                    $uri = "https://www.pcgamingwiki.com/w/api.php?action=query&prop=revisions&rvprop=content&rvslots=main&redirects=1&titles=$titlesParam&format=json"

                    $resp = $null
                    try
                    {
                        $json = $webClient.DownloadString($uri)
                        $resp = $json | ConvertFrom-Json
                    }
                    catch
                    {
                        $errorCount += $chunk.Count
                        $__logger.Warn("$extensionName - PCGamingWiki batch $batchNum failed: $($_.Exception.Message)")
                        $progress.CurrentProgressValue = $end
                        continue
                    }

                    # Build title normalization + redirect resolution maps
                    $normMap = @{}
                    if ($resp -and $resp.query -and $resp.query.normalized)
                    {
                        foreach ($n in $resp.query.normalized) { $normMap[$n.from] = $n.to }
                    }
                    $redirMap = @{}
                    if ($resp -and $resp.query -and $resp.query.redirects)
                    {
                        foreach ($r in $resp.query.redirects) { $redirMap[$r.from] = $r.to }
                    }

                    # Extract engines per resolved page title
                    $pageEngines = @{}
                    if ($resp -and $resp.query -and $resp.query.pages)
                    {
                        foreach ($prop in $resp.query.pages.PSObject.Properties)
                        {
                            $page = $prop.Value
                            if (-not $page -or $null -ne $page.missing -or -not $page.revisions) { continue }
                            $wikitext = $page.revisions[0].slots.main.'*'
                            if ([string]::IsNullOrWhiteSpace($wikitext)) { continue }

                            $found = New-Object 'System.Collections.Generic.List[string]'
                            $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
                            foreach ($m in $engineRegex.Matches($wikitext))
                            {
                                $eng = ($m.Groups[1].Value.Trim() -replace '^Engine:\s*', '').Trim()
                                if (-not [string]::IsNullOrWhiteSpace($eng) -and $seen.Add($eng))
                                {
                                    $found.Add($eng)
                                }
                            }
                            if ($found.Count -gt 0)
                            {
                                $pageEngines[$page.title] = $found
                            }
                        }
                    }

                    # Apply discovered engine tags to each game in the chunk
                    foreach ($g in $chunk)
                    {
                        $lookup = ($g.Name.Trim() -replace '[|#]', ' ').Trim()
                        if ($normMap.ContainsKey($lookup)) { $lookup = $normMap[$lookup] }
                        if ($redirMap.ContainsKey($lookup)) { $lookup = $redirMap[$lookup] }

                        if ($pageEngines.ContainsKey($lookup))
                        {
                            $addedForGame = $false
                            foreach ($eng in $pageEngines[$lookup])
                            {
                                $tagObj = $PlayniteApi.Database.Tags.Add("[Engine] $eng")
                                if ($null -eq $g.TagIds)
                                {
                                    $g.TagIds = New-Object 'System.Collections.Generic.List[Guid]'
                                }
                                if (-not $g.TagIds.Contains($tagObj.Id))
                                {
                                    $g.TagIds.Add($tagObj.Id)
                                    $addedForGame = $true
                                }
                            }
                            if ($addedForGame)
                            {
                                $PlayniteApi.Database.Games.Update($g)
                                $counterAdded++
                            }
                        }
                        else
                        {
                            $notFoundCount++
                        }
                    }
                }

                $progress.CurrentProgressValue = $end
                if ($end -lt $targets.Count)
                {
                    Start-Sleep -Milliseconds 150
                }
            }
        }
        finally
        {
            $buffered.Dispose()
            $webClient.Dispose()
        }
    }, $progressOptions) | Out-Null

    $status = if ($cancelled) { "Cancelled by user.`n`n" } else { "" }
    $PlayniteApi.Dialogs.ShowMessage(
        "${status}Engine tags added to $counterAdded game(s).`nSkipped (already tagged): $skippedAlreadyTagged`nSkipped (non-PC): $skippedNonPc`nNot found on PCGamingWiki: $notFoundCount`nBatch errors: $errorCount",
        $extensionName
    )
}
