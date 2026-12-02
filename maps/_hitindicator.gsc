// ==========================================================================
// CoD2 Hit Indicators v1.0  --  singleplayer only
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
// Kill toasts stack in the lower-center of the screen. Sounds are optional.
//
// Console cvars (set them before a map or change them in-game):
//   hi_enabled  1/0  master switch               (default 1)
//   hi_text     1/0  damage text under crosshair  (default 1)
//   hi_sound    1/0  hit / head / kill sounds     (default 1)
//   hi_count    1/0  per-mission kill counter     (default 1)
//   hi_toast    1/0  stacked kill toasts          (default 1)
// ==========================================================================

init()
{
	precacheShader( "damage_feedback" );

	// Only create cvars when missing, so config files can override them.
	if ( getcvar( "hi_enabled" ) == "" )
		setcvar( "hi_enabled", "1" );
	if ( getcvar( "hi_text" ) == "" )
		setcvar( "hi_text", "1" );
	if ( getcvar( "hi_sound" ) == "" )
		setcvar( "hi_sound", "1" );
	if ( getcvar( "hi_count" ) == "" )
		setcvar( "hi_count", "1" );
	if ( getcvar( "hi_toast" ) == "" )
		setcvar( "hi_toast", "1" );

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

	// Damage readout just below the crosshair.
	player.hi_dmgtext = newHudElem( player );
	player.hi_dmgtext.alignX = "center";
	player.hi_dmgtext.alignY = "middle";
	player.hi_dmgtext.horzAlign = "center";
	player.hi_dmgtext.vertAlign = "middle";
	player.hi_dmgtext.x = 0;
	player.hi_dmgtext.y = 32;
	player.hi_dmgtext.fontScale = 1;
	player.hi_dmgtext.alpha = 0;
	player.hi_dmgtext.archived = true;
	player.hi_dmgtext.sort = 21;
	player.hi_dmgtext setText( "" );

	// Per-mission kill counter, top-right corner (top-left is occupied by
	// objectives and the "Game Saved" message). One HUD element per count is
	// created once with its text, then only alpha is toggled during play -- in
	// SP, calling setText again on a live element can blank it. Labels 0..200
	// are created at map load; beyond that the pool grows lazily as a fallback.
	if ( getcvar( "hi_count" ) == "1" )
	{
		level.hi_killLabels = [];
		// Build the whole pool at map load. Elements created mid-mission do
		// not render their text reliably, so pre-create well past any normal
		// single-mission kill count.
		for ( i = 0; i <= 200; i++ )
			hi_createKillLabel( i );
	}

	// Five lower-center toast slots. Each has a fixed label; only alpha and
	// position change during play, so no text is ever rewritten at runtime.
	if ( getcvar( "hi_toast" ) == "1" )
	{
		level.hi_toasts = [];
		for ( i = 0; i < 5; i++ )
		{
			toast = newHudElem();
			toast.alignX = "center";
			toast.alignY = "middle";
			toast.horzAlign = "center";
			toast.vertAlign = "bottom";
			toast.x = 0;
			toast.y = -60 - i * 24;
			toast.fontScale = 1;
			toast.color = ( 1, 1, 1 );
			toast.alpha = 0;
			toast.sort = 30;
			toast setText( "ENEMY KILLED" );

			slot = spawnstruct();
			slot.elem = toast;
			slot.busy = false;
			slot.gen = 0;
			level.hi_toasts[i] = slot;
		}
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

		// Do not rewrite the counter text here. Repeatedly calling setText on
		// the same HUD element blanks it in SP; it is updated once per kill.
		wait 0.1;
	}
}

// Creates one static label for a given kill count. setText is only ever
// called here, at element creation -- never on an element already on screen.
hi_createKillLabel( index )
{
	elem = newHudElem();
	elem.alignX = "right";
	elem.alignY = "top";
	elem.horzAlign = "right";
	elem.vertAlign = "top";
	elem.x = -12;
	elem.y = 12;
	elem.fontScale = 1;
	elem.color = ( 1, 1, 1 );
	elem.alpha = 0;
	elem.sort = 100;
	elem setText( "KILLS: " + index );
	level.hi_killLabels[level.hi_killLabels.size] = elem;
}

hi_refreshCounter()
{
	if ( getcvar( "hi_count" ) != "1" )
		return;
	if ( !isdefined( level.hi_kills ) )
		level.hi_kills = 0;
	if ( !isdefined( level.hi_killLabels ) )
		return;

	// Grow the pool as needed; a new element gets its text at creation.
	while ( level.hi_killLabels.size <= level.hi_kills )
		hi_createKillLabel( level.hi_killLabels.size );

	for ( i = 0; i < level.hi_killLabels.size; i++ )
	{
		if ( i == level.hi_kills )
			level.hi_killLabels[i].alpha = 1;
		else
			level.hi_killLabels[i].alpha = 0;
	}
}

// --- Kill toasts -----------------------------------------------------------
// Each toast is a pre-created HUD element with fixed text. We only move it,
// fade it and toggle alpha -- never setText on a live element.

hi_showToast()
{
	if ( getcvar( "hi_toast" ) != "1" )
		return;
	if ( !isdefined( level.hi_toasts ) )
		return;

	index = -1;
	for ( i = 0; i < level.hi_toasts.size; i++ )
	{
		if ( !level.hi_toasts[i].busy )
		{
			index = i;
			break;
		}
	}
	if ( index == -1 )
		index = 0; // all slots busy: recycle the oldest one

	gen = level.hi_toasts[index].gen + 1;
	level.hi_toasts[index].gen = gen;
	level.hi_toasts[index] thread hi_toastLife( index, gen );
}

hi_toastLife( index, gen )
{
	slot = level.hi_toasts[index];
	slot.busy = true;
	hi_layoutToasts();
	slot.elem.alpha = 1;

	wait 4;
	if ( slot.gen != gen )
		return;

	slot.elem fadeOverTime( 0.5 );
	slot.elem.alpha = 0;
	wait 0.5;
	if ( slot.gen != gen )
		return;

	slot.busy = false;
	hi_layoutToasts();
}

hi_layoutToasts()
{
	if ( !isdefined( level.hi_toasts ) )
		return;

	n = 0;
	for ( i = 0; i < level.hi_toasts.size; i++ )
	{
		if ( level.hi_toasts[i].busy )
		{
			level.hi_toasts[i].elem.y = -60 - n * 24;
			n++;
		}
	}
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
		label = "KILL";
		if ( head )
			label = "HEADSHOT KILL";
		sound = "hi_kill";
		level.hi_size = 24;

		// Count each enemy once. hi_dead_confirmed already blocks repeat
		// notifies; this is a second guard for the counter/toast.
		if ( !isdefined( self.hi_counted ) )
		{
			self.hi_counted = true;
			if ( getcvar( "hi_count" ) == "1" )
			{
				level.hi_kills++;
				hi_refreshCounter();
			}
			hi_showToast();
		}
	}
	else if ( head )
	{
		color = ( 1, 0, 0 );
		size = level.hi_size;
		label = "HEADSHOT  " + damage;
		sound = "hi_head";
		level.hi_size += 3;
		if ( level.hi_size > 38 )
			level.hi_size = 38;
	}
	else
	{
		color = ( 1, 1, 1 );
		size = level.hi_size;
		label = "BODY HIT  " + damage;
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
		player.hi_dmgtext.color = color;
		player.hi_dmgtext setText( label );
		player.hi_dmgtext.alpha = 1;
		player.hi_dmgtext fadeOverTime( 0.9 );
		player.hi_dmgtext.alpha = 0;
	}

	if ( getcvar( "hi_sound" ) == "1" )
		player playlocalsound( sound );
}
