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

	// Damage readout. One element per label variant, each with a localized
	// label plus setValue() for the number — the same pattern stock uses in
	// decoytown.gsc ("vehicles remaining: " + number), so label and number
	// always sit together instead of drifting apart as separate elements.
	player.hi_dmgElements = [];
	hi_createDmgElem( player, &"HITINDICATOR_BODY_HIT" );
	hi_createDmgElem( player, &"HITINDICATOR_HEADSHOT" );
	hi_createDmgElem( player, &"HITINDICATOR_KILL" );
	hi_createDmgElem( player, &"HITINDICATOR_HEADSHOT_KILL" );

	// Kill counter (localized label + numeric value in one element).
	if ( getcvar( "hi_count" ) == "1" )
	{
		level.hi_killsHud = newHudElem();
		level.hi_killsHud.alignX = "right";
		level.hi_killsHud.alignY = "top";
		level.hi_killsHud.x = 690;
		level.hi_killsHud.y = 12;
		level.hi_killsHud.fontScale = 1.0;
		level.hi_killsHud.color = ( 1, 1, 1 );
		level.hi_killsHud.alpha = 1;
		level.hi_killsHud.archived = true;
		level.hi_killsHud.sort = 100;
		level.hi_killsHud.label = &"HITINDICATOR_KILLS";
		level.hi_killsHud setValue( 0 );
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

// Creates one damage readout element with a localized label and a numeric
// value. Stock decoytown.gsc does exactly this, so the text stays together.
hi_createDmgElem( player, label )
{
	elem = newHudElem( player );
	elem.alignX = "center";
	elem.alignY = "middle";
	elem.x = 320;
	elem.y = 285;
	elem.fontScale = 0.7;
	elem.color = ( 1, 1, 1 );
	elem.alpha = 0;
	elem.archived = true;
	elem.sort = 21;
	elem.label = label;
	elem setValue( 0 );
	player.hi_dmgElements[player.hi_dmgElements.size] = elem;
}

hi_refreshCounter()
{
	if ( getcvar( "hi_count" ) != "1" )
		return;
	if ( !isdefined( level.hi_kills ) )
		level.hi_kills = 0;
	if ( !isdefined( level.hi_killsHud ) )
		return;

	// Only refresh when the value actually changed.
	if ( isdefined( level.hi_kills_last ) && level.hi_kills_last == level.hi_kills )
		return;
	level.hi_kills_last = level.hi_kills;

	level.hi_killsHud setValue( level.hi_kills );
	level.hi_killsHud.color = ( 1, 1, 1 );
	level.hi_killsHud.alpha = 1;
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
		dmgIndex = 2;
		if ( head )
			dmgIndex = 3;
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
		dmgIndex = 1;
		sound = "hi_head";
		level.hi_size += 3;
		if ( level.hi_size > 38 )
			level.hi_size = 38;
	}
	else
	{
		color = ( 1, 1, 1 );
		size = level.hi_size;
		dmgIndex = 0;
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
		// Show only the matching label element, then set its numeric value.
		for ( i = 0; i < player.hi_dmgElements.size; i++ )
			player.hi_dmgElements[i].alpha = 0;

		elem = player.hi_dmgElements[dmgIndex];
		elem.color = color;
		elem setValue( int( damage ) );
		elem.alpha = 1;
		elem fadeOverTime( 0.9 );
		elem.alpha = 0;
	}

	if ( getcvar( "hi_sound" ) == "1" )
		player playlocalsound( sound );
}
