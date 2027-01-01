#requires -Version 7.0
param(
    [string] $Godot,
    [switch] $ExportWindows,
    [switch] $KeepStage
)
& "$PSScriptRoot/../verify.ps1" -Lab expedition @PSBoundParameters
