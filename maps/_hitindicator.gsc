// ==========================================================================
// CoD2 SP Tweaks v1.0  --  singleplayer only
//
// Drop-in GSC for Call of Duty 2 v1.3. Hooked from maps/_load.gsc::main().
//
// Reference implementations studied:
//   * Call of Duty 2 stock: maps/mp/gametypes/_damagefeedback.gsc
//     (damage_feedback shader, newClientHudElem, updateDamageFeedback)
//   * Letlev Edition v1.4: maps/_damagefeedback.gsc
//     (SP port: newHudElem(level.player), damageLocation, head/kill variants)
//   * Community "HitTest" pattern (MikeD / UGX): per-AI waittill("damage")
//
// Feedback: white X on body hits, red X on headshots. A lethal hit flashes a
// second, slightly offset X (double marker) regardless of hit location.
// Kill counter and damage text use localized labels + digit-only numbers.
// Sounds are optional.
//
// Console cvars (set them before a map or change them in-game):
//   hi_enabled  1/0  master switch               (default 1)
//   hi_text     1/0  damage text under crosshair  (default 1)
//   hi_sound    1/0  hit / head / kill sounds     (default 1)
//   hi_count    1/0  per-mission kill counter     (default 1)
//   friendly_fire 1/0 allow accidental ally hits (default 1)
// ==========================================================================

init()
{
	precacheShader( "damage_feedback" );
	precacheString( &"HITINDICATOR_BODY_HIT" );
	precacheString( &"HITINDICATOR_HEADSHOT" );
	precacheString( &"HITINDICATOR_KILL" );
	precacheString( &"HITINDICATOR_HEADSHOT_KILL" );
	precacheString( &"HITINDICATOR_KILLS" );

	// Only create cvars when missing, so config files can override them.
	if ( getcvar( "hi_enabled" ) == "" )
		setcvar( "hi_enabled", "1" );
	if ( getcvar( "hi_text" ) == "" )
		setcvar( "hi_text", "1" );
	if ( getcvar( "hi_sound" ) == "" )
		setcvar( "hi_sound", "1" );
	if ( getcvar( "hi_count" ) == "" )
		setcvar( "hi_count", "1" );
	// Friendly fire is allowed by default. Set to 0 to restore the stock
	// mission-fail behaviour (maps/_spawner.gsc reads this cvar).
	if ( getcvar( "friendly_fire" ) == "" )
		setcvar( "friendly_fire", "1" );

	if ( getcvar( "hi_enabled" ) != "1" )
		return;

	level.hi_kills = 0;

	player = level.player;

	// Crosshair marker. Layout follows the stock MP damage feedback element:
	// centered on screen, hidden by default, drawn above other HUD elements.
	player.hi_crosshair = newHudElem( player );
	player.hi_crosshair.alignX = "center";
	player.hi_crosshair.alignY = "middle";
	player.hi_crosshair.horzAlign = "center";
	player.hi_crosshair.vertAlign = "middle";
	player.hi_crosshair.x = 0;
	player.hi_crosshair.y = 0;
	player.hi_crosshair.alpha = 0;
	player.hi_crosshair.archived = true;
	player.hi_crosshair.sort = 20;
	player.hi_crosshair setShader( "damage_feedback", 24, 24 );

	// Second X, offset slightly. Only shown on lethal hits (double marker).
	player.hi_crosshair2 = newHudElem( player );
	player.hi_crosshair2.alignX = "center";
	player.hi_crosshair2.alignY = "middle";
	player.hi_crosshair2.horzAlign = "center";
	player.hi_crosshair2.vertAlign = "middle";
	player.hi_crosshair2.x = 4;
	player.hi_crosshair2.y = 4;
	player.hi_crosshair2.alpha = 0;
	player.hi_crosshair2.archived = true;
	player.hi_crosshair2.sort = 19;
	player.hi_crosshair2 setShader( "damage_feedback", 24, 24 );

	// Damage label (localized) just below the crosshair.
	player.hi_dmglabel = newHudElem( player );
	player.hi_dmglabel.alignX = "center";
	player.hi_dmglabel.alignY = "middle";
	player.hi_dmglabel.horzAlign = "center";
	player.hi_dmglabel.vertAlign = "middle";
	player.hi_dmglabel.x = -55;
	player.hi_dmglabel.y = 32;
	player.hi_dmglabel.fontScale = 0.7;
	player.hi_dmglabel.alpha = 0;
	player.hi_dmglabel.archived = true;
	player.hi_dmglabel.sort = 21;
	player.hi_dmglabel setText( "" );

	// Damage number (digits only, no localization needed) just right of label.
	player.hi_dmgnum = newHudElem( player );
	player.hi_dmgnum.alignX = "center";
	player.hi_dmgnum.alignY = "middle";
	player.hi_dmgnum.horzAlign = "center";
	player.hi_dmgnum.vertAlign = "middle";
	player.hi_dmgnum.x = 30;
	player.hi_dmgnum.y = 32;
	player.hi_dmgnum.fontScale = 0.7;
	player.hi_dmgnum.alpha = 0;
	player.hi_dmgnum.archived = true;
	player.hi_dmgnum.sort = 21;
	player.hi_dmgnum setText( "" );

	// Kill counter label (localized "KILLS") top-right.
	if ( getcvar( "hi_count" ) == "1" )
	{
		level.hi_killsLabel = newHudElem();
		level.hi_killsLabel.alignX = "right";
		level.hi_killsLabel.alignY = "top";
		level.hi_killsLabel.horzAlign = "right";
		level.hi_killsLabel.vertAlign = "top";
		level.hi_killsLabel.x = -70;
		level.hi_killsLabel.y = 12;
		level.hi_killsLabel.fontScale = 0.7;
		level.hi_killsLabel.color = ( 1, 1, 1 );
		level.hi_killsLabel.alpha = 1;
		level.hi_killsLabel.archived = true;
		level.hi_killsLabel.sort = 100;
		level.hi_killsLabel setText( &"HITINDICATOR_KILLS" );

		// Kill counter number (digits only) right of label.
		level.hi_killsNum = newHudElem();
		level.hi_killsNum.alignX = "right";
		level.hi_killsNum.alignY = "top";
		level.hi_killsNum.horzAlign = "right";
		level.hi_killsNum.vertAlign = "top";
		level.hi_killsNum.x = -5;
		level.hi_killsNum.y = 12;
		level.hi_killsNum.fontScale = 0.7;
		level.hi_killsNum.color = ( 1, 1, 1 );
		level.hi_killsNum.alpha = 1;
		level.hi_killsNum.archived = true;
		level.hi_killsNum.sort = 100;
		level.hi_killsNum setText( "0" );
	}

	// Consecutive hits grow the X slightly (capped), reset on a kill.
	level.hi_size = 24;

	level thread hi_monitorDamage();
}

// Keeps a lightweight damage watcher on every enemy AI. The stock game
// only sends "damage" to the victim, so one watcher per AI is required.
hi_monitorDamage()
{
	for ( ;; )
	{
		guys = getAIArray( "axis" );
		for ( i = 0; i < guys.size; i++ )
		{
			if ( isdefined( guys[i].hi_watched ) )
				continue;
			guys[i].hi_watched = true;
			guys[i] thread hi_watchVictim();
		}

		// Re-assert kill counter number each tick. Some scripted HUD changes
		// during a mission can blank a text element; this keeps it on screen.
		hi_refreshCounter();

		wait 0.1;
	}
}

hi_refreshCounter()
{
	if ( getcvar( "hi_count" ) != "1" )
		return;
	if ( !isdefined( level.hi_kills ) )
		level.hi_kills = 0;
	if ( !isdefined( level.hi_killsNum ) )
		return;

	// Only refresh when the value actually changed.
	if ( isdefined( level.hi_kills_last ) && level.hi_kills_last == level.hi_kills )
		return;
	level.hi_kills_last = level.hi_kills;

	// "" + int coerces the number to a string (otherwise the engine treats it
	// as a localized string index and crashes with "localized string not
	// precached").
	level.hi_killsNum setText( "" + level.hi_kills );
	level.hi_killsNum.color = ( 1, 1, 1 );
	level.hi_killsNum.alpha = 1;
}

hi_watchVictim()
{
	for ( ;; )
	{
		self waittill( "damage", damage, attacker, direction, point, cause );

		if ( !isdefined( attacker ) || attacker != level.player )
			continue;
		if ( !isdefined( damage ) || damage <= 0 )
			continue;

		// Once this enemy has been confirmed dead, ignore further damage
		// notifies: corpses can still be hit on some maps, and those must
		// not re-flash the KILL marker or count as another kill.
		if ( isdefined( self.hi_dead_confirmed ) )
			continue;

		// damageLocation is set by the engine before the damage notify.
		// Stock animscripts/death.gsc and pain.gsc use these exact strings.
		head = false;
		if ( isdefined( self.damageLocation ) )
		{
			if ( self.damageLocation == "head" || self.damageLocation == "helmet" )
				head = true;
		}

		killed = false;
		if ( isdefined( self.health ) && self.health <= 0 )
		{
			// Mark dead on ANY lethal notify. Scripted deaths (e.g. an enemy
			// stuck in a burning armored car) can keep emitting damage notifies;
			// the flag above then suppresses every later marker from that body.
			self.hi_dead_confirmed = true;

			// Alive-before-hit guard from Letlev's SP damagefeedback: show the
			// KILL marker only when this hit accounts for the remaining health.
			if ( damage >= self.health * -1 )
				killed = true;
		}

		hi_feedback( damage, head, killed );
	}
}

hi_feedback( damage, head, killed )
{
	if ( getcvar( "hi_enabled" ) != "1" )
		return;

	player = level.player;

	if ( killed )
	{
		// Red is reserved for headshots. A body-shot kill stays white and
		// is marked by the second X instead.
		color = ( 1, 1, 1 );
		if ( head )
			color = ( 1, 0, 0 );
		size = 30;
		labelKey = &"HITINDICATOR_KILL";
		if ( head )
			labelKey = &"HITINDICATOR_HEADSHOT_KILL";
		sound = "hi_kill";
		level.hi_size = 24;

		// Count each enemy once. hi_dead_confirmed already blocks repeat
		// notifies; this is a second guard for the counter itself.
		if ( !isdefined( self.hi_counted ) )
		{
			self.hi_counted = true;
			if ( getcvar( "hi_count" ) == "1" )
			{
				level.hi_kills++;
				hi_refreshCounter();
			}
		}
	}
	else if ( head )
	{
		color = ( 1, 0, 0 );
		size = level.hi_size;
		labelKey = &"HITINDICATOR_HEADSHOT";
		sound = "hi_head";
		level.hi_size += 3;
		if ( level.hi_size > 38 )
			level.hi_size = 38;
	}
	else
	{
		color = ( 1, 1, 1 );
		size = level.hi_size;
		labelKey = &"HITINDICATOR_BODY_HIT";
		sound = "hi_hit";
		level.hi_size += 2;
		if ( level.hi_size > 38 )
			level.hi_size = 38;
	}

	player.hi_crosshair.color = color;
	player.hi_crosshair setShader( "damage_feedback", size, size );
	player.hi_crosshair.alpha = 1;
	player.hi_crosshair fadeOverTime( 0.6 );
	player.hi_crosshair.alpha = 0;

	// Lethal hits get the second, offset X. Non-lethal hits hide it.
	if ( killed )
	{
		player.hi_crosshair2.color = color;
		player.hi_crosshair2 setShader( "damage_feedback", size, size );
		player.hi_crosshair2.alpha = 1;
		player.hi_crosshair2 fadeOverTime( 0.6 );
		player.hi_crosshair2.alpha = 0;
	}
	else
	{
		player.hi_crosshair2.alpha = 0;
	}

	if ( getcvar( "hi_text" ) == "1" )
	{
		player.hi_dmglabel.color = color;
		player.hi_dmglabel setText( labelKey );
		player.hi_dmglabel.alpha = 1;
		player.hi_dmglabel fadeOverTime( 0.9 );
		player.hi_dmglabel.alpha = 0;

		player.hi_dmgnum.color = color;
		player.hi_dmgnum setText( "" + damage );
		player.hi_dmgnum.alpha = 1;
		player.hi_dmgnum fadeOverTime( 0.9 );
		player.hi_dmgnum.alpha = 0;
	}

	if ( getcvar( "hi_sound" ) == "1" )
		player playlocalsound( sound );
}
