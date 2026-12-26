# Game Engine Checker Reforged
# Playnite Script Extension to detect and tag game engines via PCGamingWiki.
# Maintained by gOOvER (NiteForge) — originally created by darklinkpower (MIT License).

function GetMainMenuItems
{
    param($getMainMenuItemsArgs)

    $menuItem = New-Object Playnite.SDK.Plugins.ScriptMainMenuItem
    $menuItem.Description = [Playnite.SDK.ResourceProvider]::GetString("LOCGame_Engine_Checker_MenuItemAddTagSelectedGamesDescription")
    $menuItem.FunctionName = "Add-EngineTag"
    $menuItem.MenuSection = "@Game Engine Checker Reforged"
    return $menuItem
}

function GetGameMenuItems
{
    param($getGameMenuItemsArgs)

    $menuItem = New-Object Playnite.SDK.Plugins.ScriptGameMenuItem
    $menuItem.Description = [Playnite.SDK.ResourceProvider]::GetString("LOCGame_Engine_Checker_MenuItemAddTagSelectedGamesDescription")
    $menuItem.FunctionName = "Add-EngineTag"
    $menuItem.MenuSection = "Game Engine Checker Reforged"
    return $menuItem
}

function Get-SteamAppIdFromGame
{
    param([object]$Game)

    $lib = [Playnite.SDK.BuiltinExtensions]::GetExtensionFromId($Game.PluginId)
    if ($lib -eq 'SteamLibrary' -and $Game.GameId -match '^\d+$')
    {
        return $Game.GameId
    }

    if ($null -ne $Game.Links)
    {
        foreach ($link in $Game.Links)
        {
            if ($link.Url -and $link.Url -match 'store\.steampowered\.com/app/(\d+)')
            {
                return $Matches[1]
            }
        }
    }

    return $null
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

function Add-EngineTag
{
    param($scriptActionArgs)

    $extensionName = "Game Engine Checker Reforged"
    $selectedGames = @($PlayniteApi.MainView.SelectedGames)
    if ($selectedGames.Count -eq 0)
    {
        $PlayniteApi.Dialogs.ShowMessage("No games selected.", $extensionName)
        return
    }

    $counterAdded = 0
    $skippedAlreadyTagged = 0
    $notFoundCount = 0
    $errorCount = 0
    $cancelled = $false

    $progressOptions = New-Object Playnite.SDK.GlobalProgressOptions("$extensionName — Checking game engines...", $true)
    $progressOptions.IsIndeterminate = $false

    $PlayniteApi.Dialogs.ActivateGlobalProgress([System.Action[Playnite.SDK.GlobalProgressActionArgs]]{
        param($progress)

        $progress.ProgressMaxValue = $selectedGames.Count
        $progress.CurrentProgressValue = 0

        $webClient = New-Object System.Net.WebClient
        $webClient.Encoding = [System.Text.Encoding]::UTF8
        $webClient.Headers.Add("User-Agent", "GameEngineCheckerReforged/2.14 (Playnite; +https://github.com/NiteForge/GameEngineChecker)")

        $buffered = $PlayniteApi.Database.BufferedUpdate()
        try
        {
            foreach ($game in $selectedGames)
            {
                if ($progress.CancelToken.IsCancellationRequested)
                {
                    $cancelled = $true
                    break
                }

                $progress.CurrentProgressValue++
                $progress.Text = "$extensionName ($($progress.CurrentProgressValue)/$($selectedGames.Count)): $($game.Name)"

                if (-not (Test-IsPcGame -Game $game))
                {
                    continue
                }

                # Skip if game already has an [Engine] tag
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

                # Build PCGamingWiki Cargo API query (no dead Valve GetAppList/v2 dependency!)
                $steamId = Get-SteamAppIdFromGame -Game $game
                $lib = [Playnite.SDK.BuiltinExtensions]::GetExtensionFromId($game.PluginId)
                $whereClause = $null

                if ($steamId)
                {
                    $whereClause = "Steam_AppID HOLDS `"$steamId`""
                }
                elseif ($lib -eq 'GogLibrary' -and $game.GameId -match '^\d+$')
                {
                    $whereClause = "GOGcom_ID HOLDS `"$($game.GameId)`""
                }
                elseif (-not [string]::IsNullOrWhiteSpace($game.Name))
                {
                    $escapedTitle = $game.Name.Replace('"', '\"')
                    $whereClause = "_pageName=`"$escapedTitle`""
                }
                else
                {
                    $notFoundCount++
                    continue
                }

                $uri = "https://www.pcgamingwiki.com/w/api.php?action=cargoquery&tables=Infobox_game&fields=Engines%2C_pageName%3Dtitle&where=" + [System.Uri]::EscapeDataString($whereClause) + "&format=json"

                $gameInfo = $null
                try
                {
                    $json = $webClient.DownloadString($uri)
                    $gameInfo = $json | ConvertFrom-Json
                }
                catch
                {
                    $errorCount++
                    $__logger.Warn("$extensionName - PCGamingWiki lookup failed for '$($game.Name)': $($_.Exception.Message)")
                    continue
                }

                if (-not $gameInfo -or -not $gameInfo.cargoquery -or $gameInfo.cargoquery.Count -eq 0)
                {
                    $notFoundCount++
                    continue
                }

                $rawEngines = $gameInfo.cargoquery[0].title.Engines
                if ([string]::IsNullOrWhiteSpace($rawEngines))
                {
                    $notFoundCount++
                    continue
                }

                $engineParts = $rawEngines.Split(",") | ForEach-Object { $_.Trim() } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
                $addedForGame = $false
                foreach ($rawEng in $engineParts)
                {
                    $cleanEng = $rawEng -replace '^Engine:\s*', ''
                    if ([string]::IsNullOrWhiteSpace($cleanEng)) { continue }

                    $tagName = "[Engine] $cleanEng"
                    $tagObj = $PlayniteApi.Database.Tags.Add($tagName)
                    if ($null -eq $game.TagIds)
                    {
                        $game.TagIds = New-Object 'System.Collections.Generic.List[Guid]'
                    }
                    if (-not $game.TagIds.Contains($tagObj.Id))
                    {
                        $game.TagIds.Add($tagObj.Id)
                        $addedForGame = $true
                    }
                }

                if ($addedForGame)
                {
                    $PlayniteApi.Database.Games.Update($game)
                    $counterAdded++
                }
            }
        }
        finally
        {
            $buffered.Dispose()
            $webClient.Dispose()
        }
    }, $progressOptions) | Out-Null

    $msgTemplate = [Playnite.SDK.ResourceProvider]::GetString("LOCGame_Engine_Checker_ResultsMessage")
    $baseMsg = if ($msgTemplate) { $msgTemplate -f $counterAdded } else { "Engine tags added to $counterAdded game(s)." }
    $status = if ($cancelled) { "Cancelled by user.`n`n" } else { "" }
    $PlayniteApi.Dialogs.ShowMessage("$status$baseMsg`nSkipped (already tagged): $skippedAlreadyTagged`nNot found on PCGamingWiki: $notFoundCount`nErrors: $errorCount", $extensionName)
}
