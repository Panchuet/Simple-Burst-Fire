behaviour("SimpleBurstFire")

-- Keys:
--   startNonBurst         (bool)   : If true, the weapon starts in non-burst mode instead of burst mode
--   nonBurstAuto          (bool)   : If true, non-burst mode will fire in full-auto instead of semi-auto
--   nonResetting          (bool)   : If true, leftover shots carry over to the next trigger pull (M16A2 style)
--   burstCount            (int)    : Total number of shots fired per burst
--   botBurstCooldown      (float)  : Cooldown time in seconds between bursts specifically for bots
--   switchCooldown        (float)  : Lockout time in seconds before you can switch modes again, best if you match the switch animation length
--   switchKeybind         (string) : Lowercase keybind of the key you want to use to switch modes
--   switchParameterName   (string) : Name of the animator trigger parameter to play on switch
--   selectorValues        (string) : Two space-separated integers for the selector lever position per mode e.g. "0 1" (mode 0 = burst, mode 1 = non-burst)
--   selectorParameterName (string) : Name of the animator integer parameter that holds the selector lever position

function SimpleBurstFire:Start()
    local weapon = self.gameObject.GetComponent(Weapon)
    local dataContainer = self.gameObject.GetComponent(DataContainer)
    if not weapon or not dataContainer then return end

    self.weapon = weapon
    self.animator = self.gameObject.GetComponent(Animator)
    self.modeIndex = dataContainer.GetBool("startNonBurst") and 1 or 0
    self.nonBurstAuto = dataContainer.GetBool("nonBurstAuto")
    self.nonResetting = dataContainer.GetBool("nonResetting")

    self.burstCount = dataContainer.GetInt("burstCount")
    self.botBurstCooldown = dataContainer.GetFloat("botBurstCooldown")

    self.switchCooldown = dataContainer.GetFloat("switchCooldown")
    self.switchKeybind = dataContainer.GetString("switchKeybind"):lower()

    self.selectorValues = {}
    for match in (dataContainer.GetString("selectorValues") .. " "):gmatch("(.-) ") do
        table.insert(self.selectorValues, tonumber(match))
    end

    if self.animator then
        self.switchParameter = Animator.StringToHash(dataContainer.GetString("switchParameterName"))
        self.selectorParameter = Animator.StringToHash(dataContainer.GetString("selectorParameterName"))
    end

    self.switchEndTime = nil
    self.shotsFired = 0
    self.botBurstEndTime = 0
    self.burstLocked = false

    self.weapon.onSpawnProjectiles.AddListener(self, "OnSpawnProjectiles")

    self:ApplyMode()
end

function SimpleBurstFire:Update()
    if not self.weapon then return end

    if self.switchEndTime and Time.time >= self.switchEndTime then
        self.switchEndTime = nil
        self.weapon.UnlockWeapon()
    end

    if self.modeIndex == 0 then
        self:UpdateBurst()
    end

    if not self.switchEndTime
        and not self.weapon.isReloading
        and self.weapon.user
        and self.weapon.user.isPlayer
        and Input.GetKeyDown(self.switchKeybind)
    then
        self:SwitchMode()
    end
end

function SimpleBurstFire:OnEnable()
    if not self.animator then return end
    self.animator.SetInteger(self.selectorParameter, self.selectorValues[self.modeIndex + 1])
end

function SimpleBurstFire:UpdateBurst()
    local triggerReleased = not self.weapon.isHoldingFire

    if self.weapon.user and self.weapon.user.isBot then
        if self.burstLocked and Time.time >= self.botBurstEndTime then
            self:EndBurst()
        end
    elseif self.burstLocked and triggerReleased then
        self:EndBurst()
    end

    if not self.nonResetting and triggerReleased then
        self.shotsFired = 0
    end
end

function SimpleBurstFire:EndBurst()
    self.weapon.UnlockWeapon()
    self.burstLocked = false
    self.shotsFired = 0
end

function SimpleBurstFire:ApplyMode()
    self.weapon.isAuto = self.modeIndex == 0 or self.nonBurstAuto

    if self.animator then
        self.animator.SetInteger(self.selectorParameter, self.selectorValues[self.modeIndex + 1])
    end

    self.shotsFired = 0
    self.burstLocked = false
    self.botBurstEndTime = 0
end

function SimpleBurstFire:SwitchMode()
    self.modeIndex = 1 - self.modeIndex
    self.switchEndTime = Time.time + self.switchCooldown
    self.weapon.LockWeapon()

    if self.animator then
        self.animator.SetTrigger(self.switchParameter)
    end

    self:ApplyMode()
end

function SimpleBurstFire:OnSpawnProjectiles()
    if self.modeIndex ~= 0 then return end

    self.shotsFired = self.shotsFired + 1
    if self.shotsFired >= self.burstCount then
        self.weapon.LockWeapon()
        self.burstLocked = true

        if self.weapon.user and self.weapon.user.isBot then
            self.botBurstEndTime = Time.time + self.botBurstCooldown
        end
    end
end
