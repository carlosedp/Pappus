// pappus_graph.scd - the Pappus signal graph, as separate nodes.
//
// WHY THIS FILE EXISTS
//
// Pappus used to be one SynthDef. In scsynth every UGen in a running synth is
// computed every block whether anyone can hear it or not, so the resonator
// with its wet knob at zero, the delay taps with the delay dry, the LOSS
// transform with LOSS at zero, the second granulator with SOS at zero - all
// of it cost the same as if it were cranked. On a Pi 4 that was affordable;
// on a factory norns (Pi 3) the idle cost alone was most of the machine.
//
// Here every module is its own small SynthDef, the modules talk over private
// audio buses, and the engine PAUSES any node whose output cannot currently
// be heard. A paused node costs nothing. The rule that makes this sound the
// same as the single def:
//
//   In.ar returns SILENCE for a bus nobody wrote this block. So a paused
//   node is indistinguishable, downstream, from a node outputting zero - and
//   every node here is only paused when its contribution already IS zero
//   (its wet / send / amount control is at 0).
//
// Modules that process in place (LOSS, DIFFUSE, REVERB) use ReplaceOut: when
// they are paused the bus passes through untouched, which is exactly their
// dry path.
//
// Each pausable node also has an `act` control (lagged, 50 ms) multiplying
// its contribution. The engine fades `act` to 0 before pausing, so a node can
// also be taken away while it IS audible - which is what the CPU governor
// will use - without a click.
//
// Parameter names are identical to the old single def's, so the engine can
// keep sending every command to the parent group with n_set: a node that
// does not have that control ignores it.
//
// This is a .scd, not a .sc, on purpose: norns compiles every .sc under dust
// into the class library, and this is not a class. Engine_Pappus loads it at
// alloc, and the test harness in test/ loads the SAME file, so the graph that
// is tested is the graph that ships.
//
// The file evaluates to an Event:
//   defs:  { |e| -> Array of SynthDefs }      e: see below
//   order: Array of [key, defName, pausable]   in execution order
//   conds: Event of key -> { |p| Boolean }     when a pausable node is needed
//   holds: Event of key -> { |p| seconds }     how long to wait before pausing
//
// e (built by the engine, or stubbed by the tests) holds:
//   lite, bufdur, nloops

(
var lagt = 0.02, envref = 0.5;
var frnd = [0, 0.41, -0.77, 0.19, 0.93, -0.35, 0.61, -0.12];

// A swarm's sends into a destination: GRAINSWARM 1 by a, GRAINSWARM 2 by b.
// Every consumer computes its own - it is two multiplies a channel - which is
// what lets each module be its own node.
var gfeed = { arg a, b;
	var g1 = In.ar(\bg1.kr(0), 2), g2 = In.ar(\bg2.kr(0), 2);
	(g1 * Lag.kr(a, 0.05)) + (g2 * Lag.kr(b, 0.05))
};

// The activity fade every pausable node carries.
var actk = { Lag.kr(\act.kr(1), 0.05) };

// A state variable filter, 12 dB an octave: low, band and high are how much of
// each response comes out. SVF (sc3-plugins, which every norns has) and not
// SOS, LPF or RHPF, because these are played: those keep a state scaled by the
// cutoff, and thump when it moves fast (measured). SVF's own res knob is
// damping under a fourth root; this takes a plain Q.
var svf = { arg in, freq, q, low = 0, band = 0, high = 0;
	SVF.ar(in, freq, (1 - (0.5 / q)).max(0) ** 4, low, band, high, 0, 0)
};

// LOOP RECORDING's modes, the control mloop / nloop:
//   0  the buffer is an ordinary capture, or a file (everything as ever)
//   1  REC: the first pass, from position 0, its length not known yet
//   2  the buffer is a recorded loop, playing
//   3  OVERDUB: the same, with the input added where the tape plays
// The script holds LOCK on in 1-3, so the capture node leaves the buffer
// alone and the record node (recdef) is the only one writing.
//
// A swarm's loop length in samples. A recorded loop is a whole number of
// them, and takes its length at once: a glide would put every head that
// starts with it in the wrong place.
var looplen = { arg buflen, mode, frames;
	(Lag.kr(buflen, 0.1 * (mode < 0.5)) * SampleRate.ir)
		.round(mode > 0.5).clip(4800, frames)
};
// how long the end of a recorded loop runs on into its start, in samples:
// short, so a hit on the first beat keeps its attack
var loopxf = 144;
// is a tape moving one sample at a time, either way?
var loopunit = { arg spd; (spd.abs - 1).abs < 0.00001 };

// One looping player per bank, pointed at the chosen file - what LITE always
// did. FULL used to run every file in audio/ continuously and Select between
// them; switching was a hard cut either way, so the only thing this changes
// is where in the new file a switch lands.
var loopplay = { arg nloops, sel, rate;
	var nums = \loopnums.kr(0 ! nloops);
	var bn = Select.kr(sel.clip(0, nloops - 1), nums);
	PlayBuf.ar(2, bn, rate * BufRateScale.kr(bn), loop: 1)
};

// GRAINSWARM, capture, in three nodes: input select, TILT (in place, and
// paused while TILT is 0 - two shelves a side that would otherwise run at
// 0 dB forever), then the sound-on-sound record loop and the dry
// passthrough share of SOS's crossfade. Select and record always run - the
// buffer must keep recording whether or not grains are playing.
var capseldef = { arg name, pfx;
	SynthDef(name, {
		var in = In.ar(\bin.kr(0), 2);
		var ssel = (pfx ++ "src").asSymbol.kr(1).round(1);
		var sst = Lag.kr((ssel > 1.5) * (ssel < 2.5), 0.02);
		var sml = Lag.kr((ssel > 2.5) * (ssel < 3.5), 0.02);
		var smr = Lag.kr((ssel > 3.5) * (ssel < 4.5), 0.02);
		Out.ar(\bout.kr(0), [
			(in[0] * (sst + sml)) + (in[1] * smr),
			(in[1] * (sst + smr)) + (in[0] * sml)
		]);
	})
};

var tiltdef = { arg name, pfx;
	SynthDef(name, {
		var c = In.ar(\bout.kr(0), 2);
		var mtl = Lag.kr((pfx ++ "tilt").asSymbol.kr(0), 0.05).clip(-1, 1);
		var t = c.collect({ arg x;
			BHiShelf.ar(BLowShelf.ar(x, 700, 1, 0 - (mtl * 12)), 700, 1, mtl * 12)
		});
		ReplaceOut.ar(\bout.kr(0), c + ((t - c) * actk.value));
	})
};

var capdef = { arg name, pfx;
	var k = { arg n, d; (pfx ++ n).asSymbol.kr(d) };
	SynthDef(name, {
		var cap = In.ar(\bcap.kr(0), 2);
		var bufl = \bufl.kr(0), bufr = \bufr.kr(0);
		var src = k.("src", 1), msos = k.("sos", 0),
			mlock = k.("lock", 0), mbuflen = k.("buflen", 8);
		var run = \run.kr(1);
		var ssel, capl, capr, frames, sos, sosret, sosin, srcon,
			wlen, wphase, oldl, oldr, sxf;
		ssel = src.round(1);
		capl = cap[0];
		capr = cap[1];
		frames = BufFrames.kr(bufl);
		sos = Lag.kr(msos, lagt).max(mlock).clip(0, 1);
		// SOURCE OFF (1) and FILE (5) record nothing and HOLD the buffer:
		// retention 1. This used to keep only SOS's share, so OFF with SOS
		// at 0 wrote zeros over the buffer - a loaded sample vanished the
		// moment it was unlocked, though the script (and its picture of
		// the buffer) took OFF to hold it.
		srcon = Lag.kr((ssel > 1.5) * (ssel < 4.5), 0.02);
		sosret = (sos * 1.05).clip(0, 1).max(1 - srcon);
		sosin = ((1 - sos) * 4).clip(0, 1) * Lag.kr(run, 0.02) * srcon;
		wlen = (Lag.kr(mbuflen, 0.1) * SampleRate.ir).clip(4800, frames);
		wphase = Phasor.ar(0, BufRateScale.kr(bufl), 0, wlen);
		oldl = BufRd.ar(1, bufl, wphase, 1, 1);
		oldr = BufRd.ar(1, bufr, wphase, 1, 1);
		BufWr.ar(((capl * sosin) + (oldl * sosret)).clip2(1), bufl, wphase, 1);
		BufWr.ar(((capr * sosin) + (oldr * sosret)).clip2(1), bufr, wphase, 1);
		sxf = (Lag.kr(msos, lagt).max(mlock).max(Lag.kr(ssel > 4.5, lagt))
			.clip(0, 1) / 0.6).clip(0, 1);
		// a recorded loop is something to play along to: the input stays up
		sxf = sxf * (1 - Lag.kr(k.("loop", 0) > 0.5, lagt));
		Out.ar(\bph.kr(0), wphase);
		Out.ar(\bout.kr(0), [capl, capr] * (sxf * 0.5pi).cos);
	})
};

// GRAINSWARM, voice half: the eight-voice cloud. This is the expensive one,
// and it is silent unless SOS (or LOCK) is up and a voice is gated - the
// grains are crossfaded in by the same SOS curve that fades the dry out.
// GRAINSWARM, GRAINS: a CLOCK node and eight VOICE nodes per swarm.
//
// One node used to hold all eight voices (rows) of a swarm, and a voice's
// per-grain machinery - its random draws, the seam guard, four GrainBufs -
// ran whether its row was gated or not. Measured on a Pi 3, that fixed
// part was nearly all of a swarm's cost: 11.5 points of avgCPU with one
// voice gated, 12 with all eight (HARDWARE-RESULTS.md). So the governor's
// grain steps (overlap cap, voice stealing), which only stop GRAINS, saved
// next to nothing.
//
// Now the clock (\pappus_voice1, key voice1: the name the engine and the
// governor already knew) computes what all eight voices share - the grain
// trigger, the euclid step, the scan position, the window, SWARM's shape,
// the seam guard's inputs, the output gain - and writes it to two buses:
// audio (vc: trigger, euclid step, scan position, sample-exact as before)
// and control (vk, the channels below). Each row is its own node after it,
// reading those buses in the same block, so it sees exactly what the one
// node computed. A row's node is paused while its row is ungated (or stolen
// by the governor's vmax) - its gain is already zero then, which is the
// pausing rule - so a swarm costs the clock plus the rows that play.
//
// vk channels (vki.x below). EVERY CONTROL-RATE UGEN COSTS ABOUT 0.01
// POINT OF A PI 3's avgCPU just by being there, 375 times a second (32
// copies of a chain of 100 cost 71 points, measured): a row is mostly that
// overhead, so whatever all rows can share is worked out once, here in the
// clock, and sent precomputed - the rows only do what differs between
// them.
var vki = (dur: 0, ktrig: 1, prnd: 2, warpa: 3, warpb: 4, scank: 5, headk: 6,
	guard: 7, envsel: 8, dupgain: 9, swa: 10, swb: 11, namp: 12, rup: 13,
	rdn: 14, sw7: 15, dupon: 16, strumsp: 17, durs: 18, jit: 19, apk: 20,
	bpk: 21, wl256: 22, wld: 23, wlen: 24, invf: 25, posmul: 26, posadd: 27,
	gs2: 28, sprayl: 29, sprayq: 30,
	vallow: 31);    // 31..38, one a row
var vkn = 39;

var clockdef = { arg name, pfx, sfx, bufdur;
	var k = { arg n, d; (pfx ++ n).asSymbol.kr(d) };
	SynthDef(name, {
		var bufl = \bufl.ir(0);
		var mrate = k.("rate", 8), msize = k.("size", 0.12),
			mcontour = k.("contour", 8), mbuflen = k.("buflen", 8),
			mwinstart = k.("winstart", 0), mwinend = k.("winend", 1),
			mstrum = k.("strum", 0), mscan = k.("scan", 0.666),
			mscanmode = k.("scanmode", 1), mdelay = k.("delay", 0.25),
			mspray = k.("spray", 0),
			melen = k.("elen", 1),
			mswarm = k.("swarm", 0), mswarmmode = k.("swarmmode", 1),
			mlock = k.("lock", 0), msos = k.("sos", 0),
			mplay = k.("play", 1), msrc = k.("src", 1), mrsize = k.("rsize", 0);
		var gates = ("gates" ++ sfx).asSymbol.kr([1, 0, 0, 0, 0, 0, 0, 0]);
		var envnums = \envnums.kr(0 ! 17);
		var run = \run.kr(1), t_sync = \t_sync.tr(0);
		// The governor's handles on a cloud (see Engine_Pappus prGovern).
		// dupcut fades SWARM's duplicate grains out; gcap caps how many
		// grains a voice may have sounding at once, by shortening them;
		// vmax steals voices (the top rows give way, and their nodes pause
		// - the engine's conds count the rows the same way). At their
		// defaults none of them does anything.
		var dupcut = Lag.kr(\dupcut.kr(1), 0.15);
		var gcap = Lag.kr(\gcap.kr(1000), 0.3);
		var vmax = \vmax.kr(8);
		var vcount = 0, vallow;
		var wphase = In.ar(\bph.ir(0), 1);
		var frames, wlen, loopfrac, wpos, winlo, winhi, winspan, winspansec,
			dur, gph, trig, ktrig, estep, scanstretch, delaypos, scanpos,
			envsel, nvoices, swarm, dupgain, swiva, swivb, unison, strumsp,
			prnd, warpa, warpb, gover, sxf, scank, headk, guard, dsp, namp,
			rup, rdn, gscale, durs, sprayl;

		frames = BufFrames.kr(bufl);
		wlen = (Lag.kr(mbuflen, 0.1) * SampleRate.ir).clip(4800, frames);
		loopfrac = wlen / frames;
		wpos = wphase / wlen;
		winlo = Lag.kr(mwinstart, lagt).clip(0, 0.99);
		winhi = Lag.kr(mwinend, lagt).clip(0.01, 1).max(winlo + 0.01);
		winspan = winhi - winlo;
		winspansec = (winspan * wlen / SampleRate.ir).max(0.002);
		dur = Lag.kr(msize, lagt).clip(0.002, 8).min(winspansec)
			.min(gcap / Lag.kr(mrate, lagt).max(0.05));

		gph = Phasor.ar(K2A.ar(t_sync),
			Lag.kr(mrate, lagt).max(0.05) * SampleDur.ir, 0, 1);
		trig = ((gph - Delay1.ar(gph)) < 0) + Impulse.ar(0);
		trig = trig * (run > 0.5);
		estep = Stepper.ar(trig, 0, 0, (melen - 1).max(0), 1);

		// TWO RATES. When a grain starts and which voices it starts on (the
		// euclid step, the gates, strum) stay at audio rate, and so does
		// WHERE it starts - the scan position. Dense grains at 1x read the
		// same timeline and add up coherently; a position even a few
		// samples stale per grain smears that into comb filtering (measured:
		// -2.4 dB and a hollow sound at 200 Hz in delay-follow).
		//
		// What only supplies a random VALUE for a grain - spray offset, pan,
		// jitter, whether the probability coin lands - is drawn at control
		// rate. GrainBuf samples its inputs once, at the trigger, so the
		// only difference is that a grain's draws are made at the trigger
		// before it rather than its own: still one fresh, independent draw
		// per grain.
		//
		// ktrig: a control-rate trigger in the block after each grain
		// trigger. Trig1 holds for exactly one block, so it is always still
		// high at the start of the next one, which is what A2K samples.
		ktrig = A2K.kr(Trig1.ar(trig, ControlDur.ir));

		// SCAN, measured from the record head: the head plus an offset that
		// runs at (scan speed - 1). Measured this way, a pause and resume
		// keeps where the grains sit relative to the live audio, instead of
		// resuming at an arbitrary distance from it.
		scanstretch = (wpos + Phasor.ar(0,
			((Lag.kr(mscan, lagt) * 3) - 2) / (wlen.max(1)), 0, 1)).wrap(0, 1);
		delaypos = (wpos - (Lag.kr(mdelay, lagt)
			/ Lag.kr(mbuflen, 0.1).max(0.1))).wrap(0, 1);
		scanpos = Select.ar(mscanmode - 1, [
			scanstretch, K2A.ar(Lag.kr(mscan, lagt)), delaypos, delaypos
		]);

		// THE SEAM GUARD (in each voice) works at control rate from these.
		scank = A2K.kr(scanpos);
		headk = A2K.kr(wphase);
		guard = Lag.kr(msos, lagt).max(mlock) < 0.95;

		envsel = Select.kr(mcontour.clip(0, 16), envnums);
		vallow = gates.collect({ arg gt;
			vcount = vcount + (gt > 0.001);
			vcount <= vmax
		});
		// gates are levels, not just on/off - the sum is what normalises
		nvoices = (gates * vallow).sum.max(1);

		swarm = Lag.kr(mswarm, lagt).clip(0, 1);
		dupgain = (swarm * 3).clip(0, 1) * dupcut;
		dsp = (swarm * 0.4) + ((swarm ** 4) * 6);
		namp = (swarm * 0.25) + ((swarm ** 4) * 1.5);
		swiva = Select.kr(mswarmmode - 1, [0, -7, -12,  7]);
		swivb = Select.kr(mswarmmode - 1, [0,  7,  12, 12]);
		unison = (swivb - swiva).abs < 0.5;
		// the fastest and slowest a voice's grains can play, as ratios of its
		// own pitch - SWARM's duplicates included, when they are sounding
		rup = 2 ** (((swivb.max(0) + dsp + namp) * (dupgain > 0.001)) / 12);
		rdn = 2 ** (((swiva.min(0) - dsp - namp) * (dupgain > 0.001)) / 12);

		strumsp = (Lag.kr(mstrum, lagt).clip(0, 0.125)
			* (1 / Lag.kr(mrate, lagt).max(0.05))).clip(0, 2);

		prnd = TRand.kr(0, 1, ktrig);
		warpa = LFNoise2.kr(0.3 + (mspray * 3));
		warpb = LFNoise2.kr(0.2 + (mspray * 2));

		// THE OUTPUT GAIN, the same for every voice, so each voice applies
		// it to its own grains and their sum is what one node made.
		// Normalised by the voices that play, and a capped overlap as the
		// overlap it now is, so the cap thins the cloud without making it
		// quieter. SOURCE FILE plays the buffer at full, as LOCK does.
		// PLAY: the cloud is silent in TAPE mode (the tape node plays the
		// buffer instead), faded over 50 ms so the switch doesn't click.
		// RANDOM's SIZE shortens grains, on average to about 2 ** (-1.25 *
		// amount) of their length: that much less overlap.
		gover = (Lag.kr(msize, lagt) * Lag.kr(mrate, lagt)).min(gcap);
		gover = (gover * (2 ** (Lag.kr(mrsize, lagt) * -1.25))).clip(2, 40);
		sxf = (Lag.kr(msos, lagt).max(mlock).max(Lag.kr(msrc > 4.5, lagt))
			.clip(0, 1) / 0.6).clip(0, 1);
		gscale = (1 / nvoices.sqrt) * (2 / gover).sqrt * 1.66
			* (sxf * 0.5pi).sin * actk.value * Lag.kr(mplay < 1.5, 0.05);

		durs = dur * SampleRate.ir;
		sprayl = Lag.kr(mspray, lagt);
		Out.ar(\bvc.ir(0), [trig, estep, scanpos]);
		Out.kr(\bvk.ir(0), [dur, ktrig, prnd, warpa, warpb, scank, headk,
			guard, envsel, dupgain,
			swiva - dsp, swivb + dsp, namp, rup, rdn, swarm * 0.7,
			dupgain > 0.001, strumsp, durs,
			(dur * 0.04).min(0.008) / bufdur,     // a grain's jitter, at most
			winspan * wlen, winlo * wlen,         // window, in samples
			wlen - 256, wlen - durs - 256, wlen, 1 / frames,
			winspan * loopfrac, winlo * loopfrac, // window, as a buffer fraction
			// the output gain with SWARM's unison boost and the duplicates'
			// normalisation in it
			gscale * (1 + (unison * swarm * 0.8)) / (1 + (2 * dupgain)).sqrt,
			sprayl, sprayl * 0.25] ++ vallow);
	})
};

// RANDOM: values of its own for every grain of every row, drawn here and
// added on by the rows. vr has four channels a row: PITCH (semitones), SIZE
// (0 or less, as a share of the length), TIMING (seconds late), LEVEL (which
// copy of the envelopes, below). All are 0 at rest, and a control bus keeps
// its value, so the node is paused while its four knobs are at 0. Its cond
// is those knobs alone: paused with a knob up, it would leave values behind.
//
// - PITCH moves a grain up or down by as much as the knob says, to a note of
//   the scale: rscale has, for each of the twelve, how far to the nearest.
// - SIZE only shortens (to 1/8 at most). The seam guard works with the full
//   length, and a grain shorter than it thinks is always safe.
// - TIMING only delays, and less than one step of RATE with PHASE's delay
//   counted in: the clock keeps the tempo, and no grain is still waiting
//   when the next is due (TDelay would drop that one).
// - LEVEL picks a quieter copy of the grain's envelope. The output can't be
//   scaled per grain - grains overlap - but each keeps the envelope it
//   started with, so this costs the rows one addition.
// The engine makes the copies: nenv shapes in a row, at full, and then again
// at each lower level, down to 1/envlevels.
var envlevels = 8, nenv = 17;
var rnddef = { arg name, pfx, sfx;
	var k = { arg n, d; (pfx ++ n).asSymbol.kr(d) };
	SynthDef(name, {
		var pitches = ("pitches" ++ sfx).asSymbol.kr(0 ! 8);
		var rscale = \rscale.kr(0 ! 12);
		var vk = In.kr(\bvk.ir(0), vkn);
		var ktrig = vk[vki[\ktrig]], dur = vk[vki[\dur]], strumsp = vk[vki[\strumsp]];
		var rpitch = k.("rpitch", 0), rsize = k.("rsize", 0) * -3,
			rtime = k.("rtime", 0), rlevel = k.("rlevel", 0) * (envlevels - 1);
		var room = 0.95 / k.("rate", 8).max(0.05), some = rpitch > 0.5;
		var least = (0.002 / dur).min(1) - 1;
		Out.kr(\bvr.ir(0), 8.collect({ arg i;
			var u = { TRand.kr(0, 1, ktrig) };
			var to = (pitches[i] + (TRand.kr(-1, 1, ktrig) * rpitch)).round(1);
			[
				(to + Select.kr(to % 12, rscale) - pitches[i]) * some,
				((2 ** (u.() * rsize)) - 1).max(least),
				(room - (strumsp * i)).max(0) * (u.() * rtime),
				(u.() * rlevel).round(1) * nenv
			]
		}).flat);
	})
};

// One voice (row i) of a swarm: its grains, from the clock's buses. Only
// what differs between rows is computed here (see the vk channels above).
// Buses and buffers are fixed for the engine's life, so they're .ir.
var slotdef = { arg name, pfx, sfx, bufdur, i;
	var k = { arg n, d; (pfx ++ n).asSymbol.kr(d) };
	SynthDef(name, {
		var bufl = \bufl.ir(0), bufr = \bufr.ir(0), gpat = \pat.ir(0);
		var mspraymode = k.("spraymode", 1), melen = k.("elen", 1),
			mephase = k.("ephase", 0), mreverse = k.("reverse", 0);
		var pitches = ("pitches" ++ sfx).asSymbol.kr(0 ! 8);
		var gates = ("gates" ++ sfx).asSymbol.kr([1, 0, 0, 0, 0, 0, 0, 0]);
		var probs = ("probs" ++ sfx).asSymbol.kr(1 ! 8);
		var vc = In.ar(\bvc.ir(0), 3), vk = In.kr(\bvk.ir(0), vkn);
		var trig = vc[0], estep = vc[1], scanpos = vc[2];
		var x = { arg key; vk[vki[key]] };
		// this row's draws from RANDOM, all 0 while it is paused
		var vr = In.kr(\bvr.ir(0) + (i * 4), 4);
		var dur = x.(\dur) + (x.(\dur) * vr[1]), envsel = x.(\envsel) + vr[3];
		var ktrig = x.(\ktrig), durs = x.(\durs),
			wlen = x.(\wlen), headk = x.(\headk), vallow = vk[vki[\vallow] + i];
		var sm = mspraymode - 1;
		var vtrig, dtrig, rnd, rnd2, off, pan, o, pos, g, coin, egate;
		var main, da, db, dupa, vg, sg, rate, rs, rev;

		// AUDIO-RATE WORK IS THE OTHER PART OF WHAT A ROW COSTS. So every
		// control-rate factor is multiplied together at control rate first,
		// and the audio is touched once: the trigger by one gain, the
		// position by one multiply-add, the output by one gain each for the
		// grains and their duplicates.
		coin = ((x.(\prnd) + frnd[i]).wrap(0, 1)) < probs[i];
		egate = Index.ar(gpat, (estep + (mephase * i)).floor % melen.max(1));
		vtrig = TDelay.ar(trig * egate * ((gates[i] > 0.001) * vallow * coin),
			(x.(\strumsp) * i) + vr[2]);
		dtrig = vtrig * x.(\dupon);
		rnd = TRand.kr(-1, 1, ktrig);
		rnd2 = TRand.kr(-1, 1, ktrig);
		off = Select.kr(sm, [rnd, rnd, x.(\warpa), x.(\warpa)]) * x.(\sprayq);
		pan = Select.kr(sm, [rnd2, 0, x.(\warpb), 0]) * x.(\sprayl);
		o = off + (TRand.kr(-1, 1, ktrig) * x.(\jit));
		rate = (pitches[i] + vr[0]).midiratio;

		// THE SEAM GUARD. While the buffer is recording, the record head
		// is a seam: new audio on one side, the previous lap on the
		// other. A grain that plays across it steps from one to the other,
		// and that step is a click - the clicks reported with long grains.
		// Above unison a grain outruns the head and catches it; below, the
		// head comes round the loop and overwrites what the grain has yet
		// to read. So before each grain, its start is moved just far
		// enough that neither can happen at its pitch (including SWARM's
		// detuned duplicates) and length - older audio for a fast grain,
		// newer for a slow one. It also stops a grain from running past
		// the end of the loop into whatever lies beyond it in the 60 s
		// buffer. When nothing would cross, nothing moves.
		//
		// REVERSE: each grain's coin, drawn like the other per-grain
		// values. A reversed grain covers the same stretch of buffer a
		// forward one would - [pos, pos + span] - read from the top down,
		// so turning REVERSE up turns the cloud around without moving it.
		rev = TRand.kr(0, 1, ktrig) < mreverse;
		rs = rate * (1 - (2 * rev));

		// (For a reversed grain the guard's limits differ. Read top down,
		// it moves away from the record head, so it only needs to start
		// wholly behind it - span plus margin. The head, though, comes
		// round the loop towards the bottom of the region, so the region
		// must be read before it arrives: no further back than the loop
		// less one grain's duration.)
		sg = { var rhi, span, pk, d, dmin, dmax, pnew;
			rhi = rate * x.(\rup);
			span = durs * rhi;
			pk = ((x.(\scank) + o).wrap(0, 1) * x.(\apk)) + x.(\bpk);
			d = (headk - pk).wrap(0, wlen);
			dmin = Select.kr(rev, [(span - durs).max(0) + 256, span + 256]);
			dmax = Select.kr(rev, [
				x.(\wl256) - (durs * (1 - (rate * x.(\rdn))).max(0)),
				x.(\wld)
			]).max(dmin);
			pnew = (headk - d.clip(dmin, dmax)).wrap(0, wlen);
			// guard off (frozen): only the loop-end clamp applies
			pnew = (((pnew - pk) * x.(\guard)) + pk)
				.min((x.(\wl256) - span).max(0));
			// a reversed grain starts at the top of its region
			((pnew - pk) + (rev * span)) * x.(\invf)
		}.value;
		pos = ((scanpos + o).wrap(0, 1) * x.(\posmul)) + (x.(\posadd) + sg);
		g = Lag.kr(gates[i] * vallow, 0.02);

		main = Balance2.ar(
			GrainBuf.ar(1, vtrig, dur, bufl, rs, pos, 2, 0, envsel, 16),
			GrainBuf.ar(1, vtrig, dur, bufr, rs, pos, 2, 0, envsel, 16),
			pan);

		da = (LFNoise2.kr(0.07 + (i * 0.011)) * x.(\namp)) + x.(\swa);
		db = (LFNoise2.kr(0.09 + (i * 0.013)) * x.(\namp)) + x.(\swb);
		dupa = GrainBuf.ar(2, dtrig, dur, bufl, rs * da.midiratio, pos, 2,
			(pan - x.(\sw7)).clip2(1), envsel, 8)
			+ GrainBuf.ar(2, dtrig, dur, bufr, rs * db.midiratio, pos, 2,
				(pan + x.(\sw7)).clip2(1), envsel, 8);

		// the grains, plus the duplicates, at the row's gain: one
		// control-rate factor (vg), applied once
		vg = g * x.(\gs2) * actk.value;
		Out.ar(\bout.ir(0), (dupa * (x.(\dupgain) * vg)) + (main * vg));
	})
};

// the ladder's usefulness tests: the denser swarm's grain overlap, and
// the most rows gated on either swarm
var overlap = { arg p; (p[\msize] * p[\mrate]).max(p[\nsize] * p[\nrate]) };
var rows = { arg p;
	p[\gates].count({ arg g; g > 0.001 }).max(p[\gates2].count({ arg g; g > 0.001 }))
};

// RANDOM and the rows of swarm n's grain voices, in the order list (after its
// clock)
var slotrows = { arg n, ph, g, buf, bufr, pat;
	[[("rnd" ++ n).asSymbol, ("pappus_rnd" ++ n).asSymbol, true,
		[\bvk, ("vk" ++ n).asSymbol, \bvr, ("vr" ++ n).asSymbol]]]
	++ 8.collect({ arg i;
		[("v" ++ n ++ "s" ++ i).asSymbol, ("pappus_v" ++ n ++ "s" ++ i).asSymbol, true,
			[\bvc, ("vc" ++ n).asSymbol, \bvk, ("vk" ++ n).asSymbol, \bvr, ("vr" ++ n).asSymbol, \bout, g,
				\bufl, buf, \bufr, bufr, \pat, pat]]
	})
};

// is row i of a swarm needed: gated, and among the vmax rows allowed to
// play (counted the way the clock's vallow counts them)
var slotok = { arg gates, i, vmax;
	var n = 0, ok = false;
	gates.do({ arg gt, j; if(gt > 0.001) { n = n + 1 }; if(j == i) { ok = (gt > 0.001) and: { n <= vmax } } });
	ok
};

// GRAINSWARM, TAPE: the buffer played straight, as a loop, instead of as
// grains (PLAY = TAPE). The loop is the active window (WIN.ST..WIN.EN), so
// those two are its start and end trim. SPEED is varispeed: pitch follows,
// negative plays backwards; the script works out SYNC's speed and sends it
// here like any other.
//
// THE LOOP POINT is a crossfade, not a jump. The playhead q runs over
// len = span - xf (xf: XFADE, 10 ms by default). Forward, the main head reads lo + xf + q;
// in its last xf frames a second head reads lo + (q - (len - xf)) - the
// start of the loop - and fades in as the main head fades out, so when q
// wraps the main head carries on from exactly where the second one is.
// Backwards it is the mirror image: the main head reads lo + q, and as q
// nears 0 the second head reads the top of the loop. Either way the second
// head is the main head moved by one loop length (-len forward, +len
// backwards). The loop lasts len / speed: the script allows for xf in SYNC.
//
// THE RECORD HEAD. Unlocked, the buffer is still being recorded, and the
// record head is a seam (new audio on one side, the previous lap on the
// other). A head that crosses it would step from one to the other: a
// click. Each head is ducked to zero within 10 ms of the record head, scaled
// by how fast the two meet - at exactly 1x they never do, and a head
// reading just behind the record head then plays the input with a short
// delay, without any dip. Frozen (LOCK, or SOS 0.95 and up), nothing ducks.
//
// It is silent unless SOS or LOCK is up, like the grains: same crossfade
// against the dry input. Pausable: needed only at TAPE with SOS or LOCK up.
//
// A RECORDED LOOP (loop 1-3, see looplen) has its join mixed into the audio,
// so over the whole buffer there is no crossfade here: the loop is exactly
// as long as it was played. This node is the loop's clock too. The trigger
// loopt starts q at 0 with REC; while the length is unknown q just runs on,
// silent, and once the script sends it, q wraps at it: a length that arrives
// late lands where it would have been. Its position goes out on blp for the
// record node, which writes there AFTER this one has read it: an overdub
// is where it was played, and isn't heard twice.
var tapedef = { arg name, pfx;
	var k = { arg n, d; (pfx ++ n).asSymbol.kr(d) };
	SynthDef(name, {
		var bufl = \bufl.kr(0), bufr = \bufr.kr(0);
		var mbuflen = k.("buflen", 8), mwinstart = k.("winstart", 0),
			mwinend = k.("winend", 1), mspeed = k.("speed", 1),
			mplay = k.("play", 1), mlock = k.("lock", 0), msos = k.("sos", 0),
			mxfade = k.("xfade", 0.01), msrc = k.("src", 1);
		var mloop = k.("loop", 0);
		var loopt = K2A.ar((pfx ++ "loopt").asSymbol.tr(0));
		var rec = (mloop > 0.5) * (mloop < 1.5);
		var t_sync = (pfx ++ "tsync").asSymbol.tr(0) * (1 - rec);
		var wphase = In.ar(\bph.kr(0), 1);
		var frames, wlen, winlo, lo, hi, span, xf, len, spd, fwd, q, off,
			main, other, f, guard, wd, dz, duck, l, r, sxf, seam, winhi, first;
		frames = BufFrames.kr(bufl);
		wlen = Select.kr(rec, [looplen.(mbuflen, mloop, frames), frames]);
		winlo = Lag.kr(mwinstart, lagt).clip(0, 0.99);
		lo = winlo * wlen;
		winhi = Lag.kr(mwinend, lagt).clip(0.01, 1).max(winlo + 0.01);
		hi = winhi * wlen;
		span = hi - lo;
		seam = 1 - ((mloop > 0.5) * (winlo < 0.00005) * (winhi > 0.99995));
		// XFADE: the loop point's crossfade, at most half the loop
		xf = (Lag.kr(mxfade, 0.1).clip(0.001, 2) * SampleRate.ir).min(span * 0.5);
		len = span - (xf * seam);
		spd = Select.kr(rec, [Lag.kr(mspeed, 0.05).clip(-4, 4), 1]);
		fwd = spd >= 0;
		q = Phasor.ar(K2A.ar(t_sync) + loopt, spd * BufRateScale.kr(bufl), 0, len, rec.neg);
		// a change of direction moves the main head by xf; lagged, that is a
		// brief pitch bend rather than a jump
		off = Lag.kr(xf * fwd * seam, 0.05);
		main = lo + off + q;
		other = main - (len * ((fwd * 2) - 1));
		f = ((fwd * (q - (len - xf))) + ((1 - fwd) * (xf - q))) / xf;
		f = f.clip(0, 1) * seam;
		// silent until the first pass is over
		first = SetResetFF.ar(loopt, ((Phasor.ar(loopt, 1, 0, 16777216, -1) >= len)
			* (mloop > 1.5)) + (mloop < 0.5));

		// The record node runs first and writes its whole block, so during
		// a block the seam is anywhere from this sample's record position to
		// one block (64 frames) past it: the duck centres on the middle of
		// that and is fully closed across it (dz), then opens over wd. Both
		// shrink to nothing as the speed nears 1x, where a head never
		// crosses the seam and a head sitting next to it must not be muted.
		guard = Lag.kr(msos, lagt).max(mlock) < 0.95;
		wd = ((spd - 1).abs * 480).clip(0, 480);
		dz = ((spd - 1).abs * 10).clip(0, 1) * 40;
		duck = { arg pos;
			var d = (pos - (wphase + 32)).wrap(wlen * -0.5, wlen * 0.5).abs;
			1 - (guard * (1 - ((d - dz) / wd.max(0.001)).clip(0, 1)))
		};
		// a loop at 1x plays whole samples, or an overdub, which can only be
		// written on them, would come back moved by what's left over
		main = Select.ar((mloop > 0.5) * loopunit.(spd), [main, main.round(1)]);
		main = main.wrap(0, wlen);
		other = other.wrap(0, wlen);
		Out.ar(\blp.kr(0), main);
		l = (BufRd.ar(1, bufl, main, 1, 4) * duck.(main) * (f * 0.5pi).cos)
			+ (BufRd.ar(1, bufl, other, 1, 4) * duck.(other) * (f * 0.5pi).sin);
		r = (BufRd.ar(1, bufr, main, 1, 4) * duck.(main) * (f * 0.5pi).cos)
			+ (BufRd.ar(1, bufr, other, 1, 4) * duck.(other) * (f * 0.5pi).sin);

		sxf = (Lag.kr(msos, lagt).max(mlock).max(Lag.kr(msrc > 4.5, lagt))
			.clip(0, 1) / 0.6).clip(0, 1);
		Out.ar(\bout.kr(0), [l, r] * (sxf * 0.5pi).sin * actk.value
			* Lag.ar(1 - first, 0.003) * Lag.kr(mplay > 1.5, 0.05));
	})
};

// GRAINSWARM, REC and OVERDUB: what a recorded loop is written with (modes
// 1 and 3 above). After the tape in the order, and paused the rest of the
// time, so it uses no `act`: a fade would be recorded.
//
// THE FIRST PASS writes the input from position 0 on, and runs loopxf past
// the end: the script sends the length up to half a bar early or late, and
// either way there is that much of what came next to join the ends with.
//
// THE JOIN. That overhang is then faded into the loop's first loopxf
// samples (which are fading in), once, in the buffer: after it, the sample
// after the last one is the first one, and nothing has to be crossfaded to
// play it.
//
// OVERDUB reads and writes at the tape's position, so it only takes the
// input while that moves one sample at a time, forwards or backwards: at
// any other speed it would write a sample twice, or skip some. dub is how
// much of the old layers each pass keeps.
//
// Whatever isn't being changed is written back as it was read, in the same
// block, which changes nothing; the join's writer waits on the buffer's
// last sample, which no loop reaches.
var recdef = { arg name, pfx;
	var k = { arg n, d; (pfx ++ n).asSymbol.kr(d) };
	SynthDef(name, {
		var cap = In.ar(\bcap.kr(0), 2);
		var pos = In.ar(\blp.kr(0), 1);
		var bufs = [\bufl.kr(0), \bufr.kr(0)];
		var mloop = k.("loop", 0), mdub = k.("dub", 1);
		var loopt = K2A.ar((pfx ++ "loopt").asSymbol.tr(0));
		var spd = Lag.kr(k.("speed", 1), 0.05);
		var frames = BufFrames.kr(bufs[0]);
		var len = looplen.(k.("buflen", 8), mloop, frames);
		// (a Phasor's trigger takes it to resetPos and then one step on)
		var rp = Phasor.ar(loopt, 1, 0, 16777216, -1);
		var over = (rp >= (len + loopxf)) * (mloop > 1.5);
		var first = SetResetFF.ar(loopt, over + (mloop < 0.5));
		var dub = Lag.kr((mloop > 2.5) * loopunit.(spd), 0.01)
			* (1 - first);
		var keep = (1 - (dub * (1 - mdub))) * (1 - first);
		var idx = Select.ar(first, [pos, rp.min(frames - 1)]);
		var jtrig = Trig1.ar(over * Delay1.ar(first), SampleDur.ir);
		var jp = Phasor.ar(jtrig, 1, 0, 16777216, -1);
		var joining = SetResetFF.ar(jtrig, jp >= loopxf);
		var jf = (jp / loopxf).clip(0, 1) * 0.5pi;
		var jidx = Select.ar(joining, [K2A.ar(frames - 1), jp]);
		bufs.do({ arg b, c;
			var old = BufRd.ar(1, b, idx, 1, 1);
			var start = BufRd.ar(1, b, jidx, 1, 1);
			var next = BufRd.ar(1, b, (jp + len).min(frames - 1), 1, 1);
			BufWr.ar(((old * keep) + (cap[c] * (first + dub))).clip2(1), b, idx, 1);
			BufWr.ar(Select.ar(joining, [start,
				((start * jf.sin) + (next * jf.cos)).clip2(1)]), b, jidx, 1);
		});
	})
};

(
defs: { arg e;
	var lite = e[\lite], nloops = e[\nloops], bufdur = e[\bufdur];
	var defs = List.new;

	defs.add(SynthDef(\pappus_in, {
		var in = LeakDC.ar([In.ar(\inbusl.kr(0), 1), In.ar(\inbusr.kr(1), 1)])
			* Lag.kr(\ingain.kr(1), 0.05);
		Out.ar(\bout.kr(0), in);
	}));

	defs.add(capseldef.(\pappus_sel1, "m"));
	defs.add(tiltdef.(\pappus_tilt1, "m"));
	defs.add(capdef.(\pappus_cap1, "m"));
	defs.add(clockdef.(\pappus_voice1, "m", "", bufdur));
	8.do({ arg i; defs.add(slotdef.(("pappus_v1s" ++ i).asSymbol, "m", "", bufdur, i)) });
	defs.add(rnddef.(\pappus_rnd1, "m", ""));
	defs.add(tapedef.(\pappus_tape1, "m"));
	defs.add(recdef.(\pappus_rec1, "m"));
	if(lite.not) {
		defs.add(capseldef.(\pappus_sel2, "n"));
		defs.add(tiltdef.(\pappus_tilt2, "n"));
		defs.add(capdef.(\pappus_cap2, "n"));
		defs.add(clockdef.(\pappus_voice2, "n", "2", bufdur));
		8.do({ arg i; defs.add(slotdef.(("pappus_v2s" ++ i).asSymbol, "n", "2", bufdur, i)) });
		defs.add(rnddef.(\pappus_rnd2, "n", "2"));
		defs.add(tapedef.(\pappus_tape2, "n"));
		defs.add(recdef.(\pappus_rec2, "n"));
	};

	// RESONATOR's GRAIN layer - noise or a loop, following the input's
	// envelope. Only needed when GRAIN and the resonator's WET are both up.
	defs.add(SynthDef(\pappus_rnoise, {
		var pgrain = \pgrain.kr(0), pgraintype = \pgraintype.kr(2);
		var pin = gfeed.(\pin1.kr(0.7), \pin2.kr(0.7));
		var pmono = (pin[0] + pin[1]) * 0.5;
		var pgwash, pgloop, pglp;
		pgwash = Select.ar((pgraintype - 1).clip(0, 2),
			[WhiteNoise.ar(1), PinkNoise.ar(1.6), Dust2.ar(1800)]);
		pgwash = BPF.ar(pgwash, 2200, 0.5);
		if(nloops > 0) {
			var s = loopplay.(nloops, pgraintype - 4, 1);
			pgloop = (s[0] + s[1]) * 0.5;
			pglp = Lag.kr(pgraintype > 3.5, 0.05);
		} {
			pgloop = DC.ar(0);
			pglp = DC.kr(0);
		};
		Out.ar(\bout.kr(0), ((pgwash * (1 - pglp)) + (pgloop * pglp))
			* Amplitude.ar(pmono, 0.003, 0.05)
			* Lag.kr(pgrain, lagt).clip(0, 1) * 4 * actk.value);
	}));

	// RESONATOR excitation: the sends in, plus GRAIN, high-passed and
	// BRIGHTNESS-filtered. Only the resonators read it, so it is paused with
	// them while WET is 0.
	defs.add(SynthDef(\pappus_rpre, {
		var pin = gfeed.(\pin1.kr(0.7), \pin2.kr(0.7));
		var pmono = (pin[0] + pin[1]) * 0.5;
		var pana = pmono + In.ar(\bnz.kr(0), 1);
		pana = HPF.ar(pana, 35);
		pana = LPF.ar(pana, 300 * (53 ** Lag.kr(\pbright.kr(0.5), lagt).clip(0, 1)));
		Out.ar(\bout.kr(0), pana);
	}));

	// The resonators' own limiter, in place on their bus - also only needed
	// while WET is up.
	defs.add(SynthDef(\pappus_rlim, {
		ReplaceOut.ar(\bout.kr(0), Limiter.ar(In.ar(\bout.kr(0), 2), 0.9, 0.02));
	}));

	// MODAL, in two tiers of twenty-four resonators. Tier A is exactly what
	// LITE always ran - partials one to three of each voice, alternating
	// sides voice by voice. Tier B is the other half, partials four to six.
	// For even voices the two together are the old FULL layout exactly; for
	// odd voices they are its mirror image, left for right. Run alone, tier A
	// is the LITE sound; that is the cut the governor makes first.
	[\a, \b].do { arg tier;
		defs.add(SynthDef(("pappus_modal_" ++ tier).asSymbol, {
			var pfrq = \pfrq.kr(0 ! 48), pamp = \pamp.kr(0 ! 48);
			var pana = In.ar(\bin.kr(0), 1);
			var prng = 0.003 * (900 ** Lag.kr(\pdamp.kr(0.35), lagt).clip(0, 1));
			var mfade = Lag.kr(\pmodel.kr(1) - 1, lagt).clip(0, 1) * 0.5pi;
			var li = [], ri = [], pfl, pfr, pal, par, pones, fmodal;
			8.do { arg v;
				var o = (v * 6) + (if(tier == \a) { 0 } { 3 });
				var a = o, b = o + 1, c = o + 2;
				// tier A: even voices a,c left; tier B flips it, so that
				// for even voices the union is "even band index = left".
				var flip = v.odd.xor(tier == \b);
				if(flip.not) {
					li = li ++ [a, c]; ri = ri ++ [b];
				} {
					ri = ri ++ [a, c]; li = li ++ [b];
				};
			};
			pones = Array.fill(li.size, 1);
			pfl = li.collect({ arg ix; Lag.kr(pfrq[ix], 0.012) });
			pfr = ri.collect({ arg ix; Lag.kr(pfrq[ix], 0.012) });
			pal = li.collect({ arg ix; Lag.kr(pamp[ix], 0.03) });
			par = ri.collect({ arg ix; Lag.kr(pamp[ix], 0.03) });
			fmodal = [
				DynKlank.ar(`[pfl, pal, pones], pana, 1, 0, prng),
				DynKlank.ar(`[pfr, par, pones], pana, 1, 0, prng)
			];
			fmodal = fmodal * (0.076 / ((1 + (prng * 12)) ** 0.12));
			Out.ar(\bout.kr(0), fmodal * mfade.cos * actk.value);
		}));
	};

	// STRING, in two tiers: A is the main comb of each voice (what LITE ran),
	// B is the detuned second comb that gives STRUCTURE its inharmonicity.
	[\a, \b].do { arg tier;
		defs.add(SynthDef(("pappus_string_" ++ tier).asSymbol, {
			var pvfrq = \pvfrq.kr(0 ! 8), pvamp = \pvamp.kr(0 ! 8);
			var pana = In.ar(\bin.kr(0), 1);
			var mfade = Lag.kr(\pmodel.kr(1) - 1, lagt).clip(0, 1) * 0.5pi;
			var sdec = 0.05 * (200 ** Lag.kr(\pdamp.kr(0.35), lagt).clip(0, 1));
			var sdet = 1 + (Lag.kr(\pstruct.kr(0), lagt).clip(-1, 1) * 0.06);
			var spos = Lag.kr(\ppos.kr(0.18), lagt).clip(0, 1);
			var fstring = DC.ar([0, 0]);
			8.do { arg i;
				var svfrq = Lag.kr(pvfrq[i].clip(20, 8000), 0.012);
				var svamp = Lag.kr(pvamp[i], 0.03);
				var period = 1 / svfrq;
				var exc = pana - DelayC.ar(pana, 0.06, spos * period);
				var voice = if(tier == \a) {
					CombL.ar(exc, 0.06, period, sdec)
				} {
					CombL.ar(exc, 0.06, period * sdet, sdec) * 0.35
				};
				fstring = fstring + Pan2.ar(voice * svamp, 0);
			};
			fstring = fstring * (0.6 / ((1 + (sdec * 3)) ** 0.3));
			Out.ar(\bout.kr(0), fstring * mfade.sin * actk.value);
		}));
	};

	// RESONATOR out: limiter, WET blend against the dry sends, brickwall.
	// ...and the two GRAINSWARM meters, here because this node always runs
	// and reads both swarm buses anyway.
	defs.add(SynthDef(\pappus_rpost, {
		var pin = gfeed.(\pin1.kr(0.7), \pin2.kr(0.7));
		var g1 = In.ar(\bg1.kr(0), 2), g2 = In.ar(\bg2.kr(0), 2);
		var fsum = In.ar(\bres.kr(0), 2);
		var fwt = Lag.kr(\pwet.kr(0), lagt).clip(0, 1);
		var presig = (pin * (fwt * 0.5pi).cos) + (fsum * (fwt * 0.5pi).sin);
		presig = Limiter.ar(presig, (-1).dbamp, 0.05);
		Out.kr(\mbus.kr(0), [
			Amplitude.kr((g1[0] + g1[1]) * 0.5, 0.01, 0.2),
			if(lite) { DC.kr(0) } { Amplitude.kr((g2[0] + g2[1]) * 0.5, 0.01, 0.2) },
			Amplitude.kr((presig[0] + presig[1]) * 0.5, 0.01, 0.2)
		]);
		Out.ar(\bout.kr(0), presig);
	}));

	// FILTER, in place on what RESONATOR hands to the delay: one shape that
	// goes from lowpass through bandpass to highpass.
	//
	// A state variable filter has all three responses at once, so MORPH is
	// how much of each comes out, and every point in between is a real
	// filter. SVF can mix them itself, but takes the levels once a block,
	// which zips; so the mix is out here. Two are enough, one for the
	// bandpass and one for whichever end is in use: that one changes over in
	// the middle, where it is silent. The bandpass has its skirts level with
	// the other two, so its peak is as tall as theirs and RES does the same
	// all along MORPH.
	//
	// SLOPE runs a second one after the first. Each then has the square root
	// of the Q, so that the pair peaks as high as the one did.
	//
	// RES makes room for its own peak by taking half of it (in dB) off the
	// whole; past full scale the output bends rather than clips, because the
	// delay's line and feedback come next. Below full scale it is untouched.
	//
	// The blend with the dry is linear: the two are the same sound, and an
	// equal-power one would swell in the middle.
	defs.add(SynthDef(\pappus_filt, {
		var sig = In.ar(\bout.kr(0), 2);
		var wet = Lag.kr(\fwet.kr(0), lagt).clip(0, 1) * actk.value;
		var morph = Lag.kr(\fmorph.kr(0), lagt).clip(0, 1) * 2;
		var steep = Lag.kr(\fslope.kr(0), 0.05).clip(0, 1);
		var q = 28 ** Lag.kr(\fres.kr(0.2), lagt).clip(0, 1);     // over 0.707
		var side = (1 - morph).abs;
		// two octaves apart at full, one down on the left and one up
		var freq = (Lag2.kr(\ffreq.kr(800), 0.04)
			* (2 ** (Lag.kr(\fspread.kr(0), lagt).clip(0, 1) * [-1, 1]))).clip(20, 18000);
		var each = (0.7071 * q) ** (1 - (steep * 0.5));
		var stage = { arg in;
			(svf.(in, freq, each, low: morph < 1, high: morph >= 1) * side)
				+ (svf.(in, freq, each, band: 1) * (1 - side))
		};
		var one = stage.(sig), two = stage.(one);
		var out = (one + ((two - one) * steep)) * (q ** -0.5);
		out = (out * 0.5).softclip * 2;
		ReplaceOut.ar(\bout.kr(0), sig + ((out - sig) * wet));
	}));

	// DELAY, write side: always running, so the line holds the recent past
	// whenever the taps come back. Writes its own phase for the taps to read.
	defs.add(SynthDef(\pappus_dwrite, {
		var dbuf = \dbuf.kr(0);
		var sdry = In.ar(\bin.kr(0), 2) + gfeed.(\sin1.kr(0), \sin2.kr(0));
		var shold = \shold.kr(0);
		var dframes = BufFrames.kr(dbuf);
		var dph = Phasor.ar(0, BufRateScale.kr(dbuf), 0, dframes);
		var stl = Lag.kr(\stilt.kr(0), lagt);
		var sxo = Lag.kr(\stiltxover.kr(900), lagt).clip(80, 8000);
		var fbtime = Lag.kr(\scycle.kr(1.0), 0.05).clip(0.005, 10);
		var fbrd = BufRd.ar(1, dbuf,
			(dph - (fbtime * SampleRate.ir)).wrap(0, dframes), 1, 2);
		var fblo = LPF.ar(fbrd, sxo);
		var fbcol = (fblo * (stl.neg * 9).dbamp) + ((fbrd - fblo) * (stl * 9).dbamp);
		var fbamt = Lag.kr(\sfb.kr(0), lagt).clip(0, 1).max(shold);
		var dwrite = ((sdry[0] + sdry[1]) * 0.5 * (1 - shold))
			+ (fbcol * fbamt * 0.98);
		var smix = Lag.kr(\swet.kr(0), lagt).clip(0, 1);
		BufWr.ar(dwrite.clip2(1.5), dbuf, dph, 1);
		Out.ar(\bph.kr(0), dph);
		Out.ar(\bout.kr(0), sdry * (smix * 0.5pi).cos);
	}));

	// DELAY, read side: eight taps. Only needed while WET is up.
	//
	// Each tap reads at (write head - tap time + drift), where drift runs at
	// (ratio - 1): at PITCH SPREAD 0 a tap sits a constant tap-time behind
	// the head, away from it the head runs fast or slow like one motor of a
	// multi-head tape machine. That is the same motion the old free-running
	// per-tap Phasor made, with one difference: the old Phasor took its
	// starting point from the tap time once, at synth start, and never
	// again - so tap times sent after load (which is all of them) did not
	// move the taps. Here they do, gliding over the 80 ms lag.
	defs.add(SynthDef(\pappus_dtaps, {
		var dbuf = \dbuf.kr(0);
		var taptimes = \taptimes.kr([0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75, 2]);
		var taplevels = \taplevels.kr([1, 0, 0, 0, 0, 0, 0, 0]);
		var tappans = \tappans.kr(0 ! 8), tappitch = \tappitch.kr(0 ! 8);
		var dph = In.ar(\bph.kr(0), 1);
		var dframes = BufFrames.kr(dbuf);
		var stl = Lag.kr(\stilt.kr(0), lagt);
		var sxo = Lag.kr(\stiltxover.kr(900), lagt).clip(80, 8000);
		var wetsig = DC.ar([0, 0]), taps;
		8.do { arg i;
			var t = Lag.kr(taptimes[i], 0.08).clip(0.001, 10);
			var ratio = 2 ** (Lag.kr(tappitch[i], lagt) / 12);
			var drift = Phasor.ar(0, BufRateScale.kr(dbuf) * (ratio - 1),
				0, dframes);
			var ph = (dph - (t.max(0.0005) * SampleRate.ir) + drift)
				.wrap(0, dframes);
			wetsig = wetsig + Pan2.ar(BufRd.ar(1, dbuf, ph, 1, 2),
				Lag.kr(tappans[i], lagt), Lag.kr(taplevels[i], lagt));
		};
		taps = LPF.ar(wetsig, sxo);
		wetsig = (taps * (stl.neg * 9).dbamp) + ((wetsig - taps) * (stl * 9).dbamp);
		Out.ar(\bout.kr(0), wetsig * actk.value);
	}));

	// DELAY diffusion, in place on the wet bus. Paused = no diffusion.
	defs.add(SynthDef(\pappus_ddiff, {
		var w = In.ar(\bout.kr(0), 2);
		var amt = Lag.kr(\sdiffuse.kr(0), lagt) * actk.value;
		ReplaceOut.ar(\bout.kr(0), 2.collect({ arg c;
			var x = w[c], sp = 1 + (c * 0.13);
			[0.0133, 0.0191, 0.0277, 0.0413].do({ arg dt;
				x = AllpassC.ar(x, 0.05, dt * sp, dt * sp * 13.5);
			});
			XFade2.ar(w[c], x, (amt * 2) - 1);
		}));
	}));

	// DELAY out: wet into the line's dry share, and its meter.
	defs.add(SynthDef(\pappus_dmix, {
		var smix = Lag.kr(\swet.kr(0), lagt).clip(0, 1);
		var ssig = In.ar(\bout.kr(0), 2)
			+ (In.ar(\bwet.kr(0), 2) * (smix * 0.5pi).sin);
		Out.kr(\mbus.kr(0), Amplitude.kr((ssig[0] + ssig[1]) * 0.5, 0.01, 0.2));
		ReplaceOut.ar(\bout.kr(0), ssig);
	}));

	// COLOUR, in four nodes: the dry sum in; DRIVE and CRUSH each in place
	// on it, each paused while its knob is 0; then out - written twice, as
	// it is (mono, for LOSS to transform) and delayed by the transform's
	// latency, so that the dry path is aligned with LOSS whether or not LOSS
	// is running. At 0 both stages are exact passthroughs (an equal-power
	// XFade2 at -1 is the dry signal alone), so pausing them is too.
	defs.add(SynthDef(\pappus_cdry, {
		Out.ar(\bout.kr(0), In.ar(\bin.kr(0), 2) + gfeed.(\kin1.kr(0), \kin2.kr(0)));
	}));

	defs.add(SynthDef(\pappus_drive, {
		var sig = In.ar(\bout.kr(0), 2);
		var dr = Lag.kr(\drive.kr(0), lagt) * actk.value;
		var dgain, dbias, dx, dy, mk;
		dgain = 1 + (dr.squared * 40);
		dbias = 1 + (dr * 6.0 * (sig < 0));
		dx = sig * dgain;
		dy = dx / (1 + (dx.abs * dbias));
		dy = LeakDC.ar(dy);
		dy = LPF.ar(dy, (16000 - (dr * 10000)).clip(500, 18000));
		mk = 1.00658 + (dr * -2.84907) + (dr.squared * 3.75126)
			+ ((dr ** 3) * -1.62992);
		dy = dy * mk;
		ReplaceOut.ar(\bout.kr(0), XFade2.ar(sig, dy, ((dr * 4).clip(0, 1) * 2) - 1));
	}));

	// CRUSH keeps its feedback loop on its own LocalIn/LocalOut.
	defs.add(SynthDef(\pappus_crush, {
		var sig = In.ar(\bout.kr(0), 2);
		var cr = Lag.kr(\crush.kr(0), lagt) * actk.value;
		var crushmode = \crushmode.kr(1);
		var fb = LocalIn.ar(2);
		var bits, q, pre, bc, crushfb, jit, sr, rd, br, crushed;
		bits = 16 - (cr * 13.5);
		q = 2 ** (bits - 1);
		pre = (sig + (fb * cr * 0.5)).tanh;
		bc = (pre * q).round / q;
		crushfb = (pre - bc).clip2(1) * 0.85;
		jit = K2A.ar(LFNoise2.kr([220, 190]).range(0.7, 1.0));
		sr = (SampleRate.ir * ((1 - cr) ** 3).linlin(0, 1, 0.004, 1.0) * jit)
			.clip(150, SampleRate.ir);
		rd = Latch.ar(sig, Impulse.ar(sr));
		br = Latch.ar(bc, Impulse.ar(sr));
		crushed = [
			Select.ar(crushmode - 1, [bc[0], rd[0], br[0]]),
			Select.ar(crushmode - 1, [bc[1], rd[1], br[1]])
		];
		LocalOut.ar(crushfb);
		ReplaceOut.ar(\bout.kr(0), XFade2.ar(sig, crushed, ((cr * 25).clip(0, 1) * 2) - 1));
	}));

	defs.add(SynthDef(\pappus_colour, {
		var sig = In.ar(\bin.kr(0), 2);
		Out.ar(\bmono.kr(0), (sig[0] + sig[1]) * 0.5);
		Out.ar(\bout.kr(0),
			DelayN.ar(sig, 0.05, (512 - BlockSize.ir + 0.5) / SampleRate.ir));
	}));

	// LOSS, in place. FULL is the real transform; LITE (and the governor's
	// cut) is the two cascaded lowpasses LITE always had.
	[\pappus_loss, \pappus_losslite].do { arg name;
		defs.add(SynthDef(name, {
			var ldry = In.ar(\bout.kr(0), 2);
			var ls = Lag.kr(\loss.kr(0), lagt).clip(0, 1);
			var lmix = (ls * 1.6).clip(0, 1) * actk.value;
			var lossmono;
			if(name == \pappus_losslite) {
				var lcut = 18000 * (0.045 ** (ls ** 2.2));
				var m = (ldry[0] + ldry[1]) * 0.5;
				lossmono = LPF.ar(LPF.ar(m, lcut), lcut);
			} {
				var lmono = In.ar(\bmono.kr(0), 1);
				var lchain = FFT(LocalBuf(512).clear, lmono, 0.5, 0);
				var lthr = Amplitude.kr(lmono, 0.02, 0.15) * 163 * ls.squared * 0.45;
				lchain = PV_MagAbove(lchain, lthr);
				lchain = PV_BrickWall(lchain, 0 - ((ls ** 2.2) * 0.86));
				lossmono = IFFT(lchain);
			};
			ReplaceOut.ar(\bout.kr(0),
				(ldry * (1 - lmix)) + ([lossmono, lossmono] * lmix));
		}));
	};

	// COLOUR's NOISE, following the dry signal's envelope.
	defs.add(SynthDef(\pappus_noise, {
		var dry = In.ar(\bin.kr(0), 2) + gfeed.(\kin1.kr(0), \kin2.kr(0));
		var noisetype = \noisetype.kr(2), noisetone = \noisetone.kr(1200);
		var ns = Lag.kr(\noise.kr(0), lagt);
		var env, nwhite, npink, ndust, nwash, nloop, nlp;
		env = Amplitude.ar((dry[0] + dry[1]) * 0.5, 0.002,
			Lag.kr(\noisedecay.kr(0.25), lagt)).clip(0, 1);
		env = (envref * ((env / envref).max(0)
			** Lag.kr(\noisedyn.kr(2), lagt).clip(0.1, 8))).clip(0, 1);
		nwhite = { WhiteNoise.ar(1) } ! 2;
		npink = { PinkNoise.ar(1.6) } ! 2;
		ndust = { Dust2.ar(1800) } ! 2;
		nwash = [
			Select.ar((noisetype - 1).clip(0, 2), [nwhite[0], npink[0], ndust[0]]),
			Select.ar((noisetype - 1).clip(0, 2), [nwhite[1], npink[1], ndust[1]])
		];
		nwash = BPF.ar(nwash, Lag.kr(noisetone, lagt).clip(60, 12000), 0.8) * 2.5;
		if(nloops > 0) {
			var s = loopplay.(nloops, noisetype - 4, Lag.kr(noisetone, 0.05) / 1200);
			nloop = [s[0], s[1]] * 0.35;
			nlp = Lag.kr(noisetype > 3.5, 0.05);
		} {
			nloop = [Silent.ar, Silent.ar];
			nlp = DC.kr(0);
		};
		Out.ar(\bout.kr(0),
			((nwash * (1 - nlp)) + (nloop * nlp)) * env * ns * 4 * actk.value);
	}));

	// WOW, BYPASS, the direct sends, and the master compressor.
	defs.add(SynthDef(\pappus_out, {
		var sig = In.ar(\bcol.kr(0), 2), in = In.ar(\bin.kr(0), 2);
		var kw = Lag.kr(\kwow.kr(0), lagt).clip(0, 1);
		var bypass = \bypass.kr(0);
		var kwd, kwf, kwm, outsig, kout, omix, mcp;
		kwd = ((kw * 0.0012) + ((kw ** 3) * 0.026));
		kwf = (kw ** 4) * 0.006;
		kwm = (LFNoise2.kr([0.08 + (kw * 0.7), 0.067 + (kw * 0.55)]) * kwd)
			+ (LFNoise2.kr([4.7, 6.1]) * kwf);
		outsig = DelayC.ar(sig, 0.08, Lag.kr(0.0005 + kwd, 0.3) + kwm);
		kout = [
			Select.ar(bypass, [outsig[0], in[0]]),
			Select.ar(bypass, [outsig[1], in[1]])
		];
		Out.kr(\mbus.kr(0), Amplitude.kr((kout[0] + kout[1]) * 0.5, 0.01, 0.2));
		omix = kout + gfeed.(\oin1.kr(0), \oin2.kr(0));
		mcp = Lag.kr(\mcomp.kr(0.2), lagt).clip(0, 1);
		outsig = Compander.ar(omix, omix,
			thresh: (1 - (mcp * 0.92)).max(0.02),
			slopeBelow: 1,
			slopeAbove: (1 - (mcp * 0.9)).max(0.1),
			clampTime: 0.006,
			relaxTime: 0.15
		);
		outsig = outsig / ((1 - (mcp * 0.92)).max(0.02)
			+ ((1 - (1 - (mcp * 0.92)).max(0.02)) * (1 - (mcp * 0.9)).max(0.1)));
		Out.ar(\bout.kr(0), outsig);
	}));

	// REVERB, in place. SHINE (the pitch-shifted regeneration) is its own
	// node, \pappus_shine, right after this one: it reads the tank's output
	// from the rw bus and writes the shifted signal to rfb, which this node
	// reads back with InFeedback - one block late, exactly the delay the old
	// LocalIn/LocalOut loop had. Paused (SHINE at 0), it writes nothing, and
	// InFeedback reads silence for a bus nobody wrote: the same as SHINE 0.
	// The PitchShift was about a third of the reverb, running whether SHINE
	// was up or not.
	defs.add(SynthDef(\pappus_reverb, {
		var outsig = In.ar(\bout.kr(0), 2);
		var ramt = Lag.kr(\rverb.kr(0), lagt).clip(0, 1) * actk.value;
		var rtl = Lag.kr(\rtime.kr(0), lagt).clip(0, 1);
		var rsize = 1 + (rtl * 2);
		var rdecay = 0.3 + (rtl.pow(1.6) * 11.7) + (rtl.pow(20) * 9988)
			+ (\rfreeze.kr(0) * 9988);
		var rdamp = 11000 - (rtl * 8000);
		var shimmerfb = InFeedback.ar(\bfb.kr(0), 1);
		// FREEZE: nothing new goes into the tank, SHINE's return included (it
		// would pile up), and what is in it stops decaying. Its size stays
		// where TIME has it, so the tail holds without its pitch bending.
		var rfrz = Lag.kr(\rfreeze.kr(0), 0.05).clip(0, 1);
		var rin = (((outsig[0] + outsig[1]) * 0.5) + shimmerfb) * (1 - rfrz);
		var rtankc, rwet;
		rtankc = [[0.0297, 0.0411, 0.0532], [0.0371, 0.0437, 0.0613]]
			.collect({ arg lens;
				var s = DC.ar(0);
				lens.do({ arg len;
					s = s + CombL.ar(rin, 0.2, (len * rsize).min(0.19), rdecay);
				});
				LPF.ar(s * 0.5, rdamp);
			});
		rwet = rtankc.collect({ arg x, c;
			var sp = 1 + (c * 0.19);
			var stages = if(lite) { [0.0149, 0.0307] }
				{ [0.0149, 0.0223, 0.0307, 0.0389] };
			stages.do({ arg dt;
				x = AllpassC.ar(x, 0.16, (dt * sp * rsize).min(0.155),
					dt * sp * rsize * 11);
			});
			x;
		});
		Out.ar(\brw.kr(0), (rwet[0] + rwet[1]) * 0.5);
		ReplaceOut.ar(\bout.kr(0),
			(outsig * (ramt * 0.5pi).cos) + (rwet * (ramt * 0.5pi).sin));
	}));

	// SHINE: the reverb tank's output pitched up and fed back into it (see
	// the reverb above). Only runs while SHINE and the reverb are both up.
	defs.add(SynthDef(\pappus_shine, {
		var rratio = 2 ** (Lag.kr(\rshimmersemi.kr(12), lagt) / 12);
		var rshifted = PitchShift.ar(In.ar(\bin.kr(0), 1), 0.15, rratio, 0, 0.008);
		Out.ar(\bout.kr(0), (rshifted * Lag.kr(\rshimmer.kr(0), lagt).clip(0, 1) * 0.9)
			.clip2(1.3) * actk.value);
	}));

	// DJ, in place on the whole mix, the reverb's tail with it: one knob,
	// a lowpass closing to the left of centre and a highpass opening to the
	// right. In the middle (a couple of hundredths each way) it is out of
	// the way altogether, and paused. Each side blends in over its own first
	// hundredths, from a cutoff at the end of hearing, so neither starting
	// nor crossing the middle has a switch in it. (14 kHz: above that SVF
	// clips its damping, and a moving cutoff steps.) Lag2, not Lag: it doesn't
	// set off at full speed, which bent the wave when the knob was thrown.
	defs.add(SynthDef(\pappus_dj, {
		var sig = In.ar(\bout.kr(0), 2);
		var x = Lag2.kr(\djf.kr(0), 0.1).clip(-1, 1);
		var side = { arg by, from, to, low, high;
			var a = (by - 0.02).max(0) / 0.98;
			var freq = from * ((to / from) ** a);
			// 24 dB an octave, flat to start with, and a little peak
			// further in
			var out = svf.(svf.(sig, freq, 0.541, low, 0, high),
				freq, 1.307 + (a * 1.1), low, 0, high);
			(out - sig) * (a * 25).clip(0, 1)
		};
		ReplaceOut.ar(\bout.kr(0), sig + ((side.(x.neg, 14000, 90, 1, 0)
			+ side.(x, 18, 7000, 0, 1)) * actk.value));
	}));

	// Master level, fade, limiter, the last two meters, and out.
	defs.add(SynthDef(\pappus_final, {
		var outsig = In.ar(\bin.kr(0), 2), mt6, mt7;
		mt6 = Amplitude.kr((outsig[0] + outsig[1]) * 0.5, 0.01, 0.2);
		outsig = LeakDC.ar(outsig) * Lag.kr(\amp.kr(1), 0.05)
			* Lag.kr(\fade.kr(1), 0.06);
		outsig = Limiter.ar(outsig, Lag.kr(\limceil.kr(0.98855), 0.1).clip(0.03, 1.0), 0.01);
		mt7 = Amplitude.kr((outsig[0] + outsig[1]) * 0.5, 0.01, 0.2);
		Out.kr(\mbus.kr(0), [mt6, mt7]);
		Out.ar(\outbus.kr(0), outsig);
	}));

	defs.asArray
},

// Execution order: key, def, pausable, then bus wiring as
// [control, busKey] pairs the engine resolves to bus indices. mbus offsets
// are the meter slots (meter1..meter7).
order: [
	[\in,      \pappus_in,       false, [\bout, \in]],
	[\sel1,    \pappus_sel1,     false, [\bin, \in, \bout, \ci1]],
	[\tilt1,   \pappus_tilt1,    true,  [\bout, \ci1]],
	[\cap1,    \pappus_cap1,     false, [\bcap, \ci1, \bph, \ph1, \bout, \g1, \bufl, \buf, \bufr, \bufr]],
	[\voice1,  \pappus_voice1,   true,  [\bph, \ph1, \bvc, \vc1, \bvk, \vk1, \bufl, \buf]]
] ++ slotrows.(1, \ph1, \g1, \buf, \bufr, \patbuf) ++ [
	[\tape1,   \pappus_tape1,    true,  [\bph, \ph1, \bout, \g1, \bufl, \buf, \bufr, \bufr, \blp, \lp1]],
	[\rec1,    \pappus_rec1,     true,  [\bcap, \ci1, \blp, \lp1, \bufl, \buf, \bufr, \bufr]],
	[\sel2,    \pappus_sel2,     false, [\bin, \in, \bout, \ci2]],
	[\tilt2,   \pappus_tilt2,    true,  [\bout, \ci2]],
	[\cap2,    \pappus_cap2,     false, [\bcap, \ci2, \bph, \ph2, \bout, \g2, \bufl, \buf2, \bufr, \buf2r]],
	[\voice2,  \pappus_voice2,   true,  [\bph, \ph2, \bvc, \vc2, \bvk, \vk2, \bufl, \buf2]]
] ++ slotrows.(2, \ph2, \g2, \buf2, \buf2r, \patbuf2) ++ [
	[\tape2,   \pappus_tape2,    true,  [\bph, \ph2, \bout, \g2, \bufl, \buf2, \bufr, \buf2r, \blp, \lp2]],
	[\rec2,    \pappus_rec2,     true,  [\bcap, \ci2, \blp, \lp2, \bufl, \buf2, \bufr, \buf2r]],
	[\rnoise,  \pappus_rnoise,   true,  [\bout, \nz]],
	[\rpre,    \pappus_rpre,     true,  [\bout, \pana, \bnz, \nz]],
	[\modal_a, \pappus_modal_a,  true,  [\bin, \pana, \bout, \res]],
	[\modal_b, \pappus_modal_b,  true,  [\bin, \pana, \bout, \res]],
	[\string_a, \pappus_string_a, true, [\bin, \pana, \bout, \res]],
	[\string_b, \pappus_string_b, true, [\bin, \pana, \bout, \res]],
	[\rlim,    \pappus_rlim,     true,  [\bout, \res]],
	[\rpost,   \pappus_rpost,    false, [\bres, \res, \bout, \pre, \mbus, [\mbus, 0]]],
	[\filt,    \pappus_filt,     true,  [\bout, \pre]],
	[\dwrite,  \pappus_dwrite,   false, [\bin, \pre, \bph, \dph, \bout, \sd, \dbuf, \dbuf]],
	[\dtaps,   \pappus_dtaps,    true,  [\bph, \dph, \bout, \wet, \dbuf, \dbuf]],
	[\ddiff,   \pappus_ddiff,    true,  [\bout, \wet]],
	[\dmix,    \pappus_dmix,     false, [\bout, \sd, \bwet, \wet, \mbus, [\mbus, 3]]],
	[\cdry,    \pappus_cdry,     false, [\bin, \sd, \bout, \cd]],
	[\drive,   \pappus_drive,    true,  [\bout, \cd]],
	[\crush,   \pappus_crush,    true,  [\bout, \cd]],
	[\colour,  \pappus_colour,   false, [\bin, \cd, \bmono, \mono, \bout, \col]],
	[\loss,    \pappus_loss,     true,  [\bmono, \mono, \bout, \col]],
	[\losslite, \pappus_losslite, true, [\bmono, \mono, \bout, \col]],
	[\noise,   \pappus_noise,    true,  [\bin, \sd, \bout, \col]],
	[\out,     \pappus_out,      false, [\bcol, \col, \bin, \in, \bout, \out, \mbus, [\mbus, 4]]],
	[\reverb,  \pappus_reverb,   true,  [\bout, \out, \brw, \rw, \bfb, \rfb]],
	[\shine,   \pappus_shine,    true,  [\bin, \rw, \bout, \rfb]],
	[\dj,      \pappus_dj,       true,  [\bout, \out]],
	[\final,   \pappus_final,    false, [\bin, \out, \outbus, \outbus, \mbus, [\mbus, 5]]]
],

// Audio buses the graph needs: key -> channels.
buses: (in: 2, ci1: 2, ci2: 2, cd: 2, g1: 2, g2: 2, ph1: 1, ph2: 1, nz: 1, pana: 1, res: 2, pre: 2,
	dph: 1, sd: 2, wet: 2, mono: 1, col: 2, out: 2, rw: 1, rfb: 1, vc1: 3, vc2: 3,
	lp1: 1, lp2: 1),

// Control buses: key -> channels (the grain clocks to their voices).
kbuses: (vk1: vkn, vk2: vkn, vr1: 32, vr2: 32),

// When each pausable node is needed, from the current parameter values.
// A node is only ever paused when its contribution is already zero, so
// these are exact, not heuristics.
conds: ({ arg c;
	[[1, \msos, \mlock, \msrc, \gates, \mplay], [2, \nsos, \nlock, \nsrc, \gates2, \nplay]]
	.do({ arg w;
		8.do({ arg i;
			c[("v" ++ w[0] ++ "s" ++ i).asSymbol] = { arg p;
				c[("voice" ++ w[0]).asSymbol].value(p)
					and: { slotok.(p[w[4]], i, p[\gvmax]) }
			};
		});
	});
	c
}.value((
	voice1: { arg p; (p[\msos].max(p[\mlock]).max((p[\msrc] > 4.5).binaryValue) > 0)
		and: { p[\gates].sum > 0.001 } and: { p[\mplay] < 1.5 } },
	voice2: { arg p; (p[\nsos].max(p[\nlock]).max((p[\nsrc] > 4.5).binaryValue) > 0)
		and: { p[\gates2].sum > 0.001 } and: { p[\nplay] < 1.5 } },
	rnd1: { arg p; #[\mrpitch, \mrsize, \mrtime, \mrlevel].any({ arg c; p[c] > 0 }) },
	rnd2: { arg p; #[\nrpitch, \nrsize, \nrtime, \nrlevel].any({ arg c; p[c] > 0 }) },
	// ...and REC and OVERDUB go by the tape's position, whatever is heard
	tape1: { arg p; ((p[\msos].max(p[\mlock]).max((p[\msrc] > 4.5).binaryValue) > 0)
		and: { p[\mplay] > 1.5 }) or: { #[1, 3].includes(p[\mloop].asInteger) } },
	tape2: { arg p; ((p[\nsos].max(p[\nlock]).max((p[\nsrc] > 4.5).binaryValue) > 0)
		and: { p[\nplay] > 1.5 }) or: { #[1, 3].includes(p[\nloop].asInteger) } },
	rec1: { arg p; #[1, 3].includes(p[\mloop].asInteger) },
	rec2: { arg p; #[1, 3].includes(p[\nloop].asInteger) },
	rnoise: { arg p; (p[\pwet] > 0) and: { p[\pgrain] > 0 } },
	modal_a: { arg p; (p[\pwet] > 0) and: { p[\pmodel] < 1.5 } },
	modal_b: { arg p; (p[\pwet] > 0) and: { p[\pmodel] < 1.5 } },
	string_a: { arg p; (p[\pwet] > 0) and: { p[\pmodel] > 1.5 } },
	string_b: { arg p; (p[\pwet] > 0) and: { p[\pmodel] > 1.5 } },
	dtaps: { arg p; p[\swet] > 0 },
	ddiff: { arg p; (p[\swet] > 0) and: { p[\sdiffuse] > 0 } },
	tilt1: { arg p; p[\mtilt] != 0 },
	tilt2: { arg p; p[\ntilt] != 0 },
	rpre: { arg p; p[\pwet] > 0 },
	rlim: { arg p; p[\pwet] > 0 },
	filt: { arg p; p[\fwet] > 0 },
	dj: { arg p; p[\djf].abs > 0.02 },
	drive: { arg p; p[\drive] > 0 },
	crush: { arg p; p[\crush] > 0 },
	loss: { arg p; p[\loss] > 0 },
	losslite: { arg p; p[\loss] > 0 },
	noise: { arg p; p[\noise] > 0 },
	reverb: { arg p; p[\rverb] > 0 },
	shine: { arg p; (p[\rverb] > 0) and: { p[\rshimmer] > 0 } }
))),

// How long a node must stay unneeded before it is paused: long enough for
// its own 20 ms parameter lags (and the 50 ms act fade) to have reached
// zero. The voices wait out the longest grain that could still be sounding.
holds: ({ arg h;
	8.do({ arg i;
		h[("v1s" ++ i).asSymbol] = h[\voice1];
		h[("v2s" ++ i).asSymbol] = h[\voice2];
	});
	h
}.value((
	voice1: { arg p; p[\msize].clip(0, 8) + 0.25 },
	voice2: { arg p; p[\nsize].clip(0, 8) + 0.25 },
	// the length can be sent before the first pass has got there
	rec1: { arg p; p[\mbuflen] + 0.5 },
	rec2: { arg p; p[\nbuflen] + 0.5 }
))),

// THE GOVERNOR'S LADDER, least audible first. Each step is applied on top
// of the ones before it. [\cut, keys] takes nodes away (fading them out);
// [\voice, control, value, useful] sets a control on both grain clocks,
// and `useful` says whether it would change anything with this patch
// (the governor passes over a step that wouldn't). No module the player
// turned up is ever removed; the last two steps steal grain voices (the
// top rows of each swarm) - only reached when everything before them was
// not enough. Since each row is its own node, a stolen row is a paused
// node: on a Pi 3 a swarm's row is about 1/8 of its 11.5 points, where
// the old single node saved next to nothing.
ladder: [
	[\cut, [\ddiff]],
	[\cut, [\modal_b, \string_b]],
	[\cut, [\loss]],
	[\voice, \dupcut, 0, { arg p; (p[\mswarm] > 0) or: { p[\nswarm] > 0 } }],
	[\voice, \gcap, 6, { arg p; overlap.(p) > 6 }],
	[\voice, \gcap, 3, { arg p; overlap.(p) > 3 }],
	[\voice, \vmax, 6, { arg p; rows.(p) > 6 }],
	[\voice, \vmax, 4, { arg p; rows.(p) > 4 }]
],

// Substitutes: when the governor cuts the key, the value runs in its place
// (if the key's own cond says it is needed). A substitute is otherwise off.
subs: (loss: \losslite),

// Parameter defaults, for the engine's copy of the current values. Only
// the ones the conds and holds read are needed.
defaults: (
	msos: 0, mlock: 0, gates: [1, 0, 0, 0, 0, 0, 0, 0], msize: 0.12, mplay: 1, msrc: 1,
	nsos: 0, nlock: 0, gates2: [1, 0, 0, 0, 0, 0, 0, 0], nsize: 0.12, nplay: 1, nsrc: 1,
	mloop: 0, nloop: 0, mbuflen: 8, nbuflen: 8,
	mrpitch: 0, mrsize: 0, mrtime: 0, mrlevel: 0,
	nrpitch: 0, nrsize: 0, nrtime: 0, nrlevel: 0,
	pwet: 0, pgrain: 0, pmodel: 1, fwet: 0, djf: 0, swet: 0, sdiffuse: 0,
	loss: 0, noise: 0, rverb: 0, rshimmer: 0,
	mtilt: 0, ntilt: 0, drive: 0, crush: 0,
	mrate: 8, nrate: 8, mswarm: 0, nswarm: 0,
	// not a param: the governor's voice cap, set by the engine (prGovLevel)
	// so the voice conds pause the rows it steals
	gvmax: 8,
	// not a pause condition: kept so the engine can restore the script's
	// output fade after ducking around a sample load
	fade: 1
),

// What LITE leaves out, and what it swaps: the engine and the tests both
// read these, so the two cannot disagree about which instrument LITE is.
liteskip: [\sel2, \tilt2, \cap2, \voice2, \rnd2, \tape2, \rec2, \modal_b, \string_b, \losslite]
	++ 8.collect({ arg i; ("v2s" ++ i).asSymbol }),
liteswap: (loss: \pappus_losslite)
)
)
