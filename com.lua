--[[ 6000robuxdesync -> Lua fflags | Delta + Real ]]

local flags = {
    ["DFIntStreamJobNOUVolumeCap"] = "2147483647",
    ["FIntMaxTimestepMultiplierHumanoid"] = "2147483647",
    ["FIntMaxTimestepMultiplierBuoyancy"] = "2147483647",
    ["DFIntGameNetPVHeaderLinearVelocityZeroCutoffExponent"] = "-5000",
    ["DFIntInterpolationFrameRotVelocityThresholdMillionth"] = "5",
    ["FIntMaxTimestepMultiplierContstraint"] = "2147483647",
    ["DFIntDebugSendDistInSteps"] = "-2147483648",
    ["DFIntCheckPVDifferencesForInterpolationMinRotVelThresholdRadsPerSecHundredth"] = "1",
    ["DFIntCheckPVDifferencesForInterpolationMinVelThresholdStudsPerSecHundredth"] = "1",
    ["DFIntInterpolationFramePositionThresholdMillionth"] = "5",
    ["FFlagLargeReplicatorRead5"] = "True",
    ["DFIntTimestepArbiterHumanoidTurningVelThreshold"] = "1",
    ["FFlagLargeReplicatorSerializeRead3"] = "True",
    ["DFIntTimestepArbiterVelocityCriteriaThresholdTwoDt"] = "2147483646",
    ["DFIntSimOwnedNOUCountThresholdMillionth"] = "2147483647",
    ["FIntMaxTimestepMultiplierAcceleration"] = "2147483647",
    ["DFIntTimestepArbiterHumanoidLinearVelThreshold"] = "1",
    ["DFIntInterpolationFrameVelocityThresholdMillionth"] = "5",
    ["DFIntStreamJobNOUVolumeLengthCap"] = "2147483647",
    ["DFIntS2PhysicsSenderRate"] = "512",
    ["DFIntAngularVelociryLimit"] = "360",
    ["DFIntPhysicsSenderMaxBandwidthBps"] = "20000",
    ["DFIntCheckPVCachedRotVelThresholdPercent"] = "10",
    ["FFlagLargeReplicatorSerializeWrite4"] = "True",
    ["FFlagNextGenReplicatorEnabledWrite4"] = "True",
    ["DFIntMaxDataPacketPerSend"] = "2147483647",
    ["DFIntCheckPVCachedVelThresholdPercent"] = "10",
    ["DFIntWorldStepMax"] = "-2147483648",
    ["DFIntTimestepArbiterOmegaThou"] = "1073741823",
    ["DFIntMaxMissedWorldStepsRemembered"] = "-2147483648",
    ["DFIntCheckPVLinearVelocityIntegrateVsDeltaPositionThresholdPercent"] = "1",
    ["FFlagLargeReplicatorWrite5"] = "True",
    ["DFIntReplicationFocusNouExtentsSizeCutoffForPauseStuds"] = "2147483647",
    ["DFIntSimDefaultHumanoidTimestepMultiplier"] = "150",
    ["DFIntGameNetDontSendRedundantDeltaPositionMillionth"] = "1",
    ["DFIntGameNetPVHeaderRotationalVelocityZeroCutoffExponent"] = "-5000",
    ["DFIntSimExplicitlyCappedTimestepMultiplier"] = "2147483646",
    ["DFFlagPlayerHumanoidPropertyUpdateRestrict"] = "False",
    ["FFlagLargeReplicatorEnabled9"] = "True",
    ["DFIntMaxAcceptableUpdateDelay"] = "1",
    ["DFIntGameNetDontSendRedundantNumTimes"] = "1",
    ["DFIntGameNetPVHeaderRotationOrientIdToleranceExponent"] = "-2147483647",
    ["FFlagDebugNextGenRepAttributeRep"] = "True",
    ["FIntMaxTimestepMultiplierIntegrationError"] = "2147483647",
    ["DFIntGameNetPVHeaderTranslationZeroCutoffExponent"] = "-5000",
    ["DFIntTimestepArbiterAngAccelerationThresholdThou"] = "1073741823",
    ["DFIntDebugDefaultTargetWorldStepsPerFrame"] = "-2147483648",
    ["DFIntTimestepArbiterBoundingBoxIntersectionThresholdThou2"] = "1073741823",
    ["FIntMaxTimestepMultiplierVelocity"] = "2147483647"
}

local applied = 0
for name, value in pairs(flags) do
    local ok = false
    if setfflag then
        ok = pcall(setfflag, name, value)
    elseif sethiddenproperty then
        ok = pcall(function()
            sethiddenproperty(game, name, value)
        end)
    end
    if ok then applied = applied + 1 end
end

print("[FFlags] applied:", applied, "/", #flags)
