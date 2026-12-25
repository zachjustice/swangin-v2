"""Synthesize all audio offline with make soundtrack (NumPy and imageio-ffmpeg).

For a subset, pass job names to python3 tools/soundtrack.py.
    foley bark wilds     Effects and ambience
    flyby points    Near misses and impacts
    ridge hunt end  Music
"""

from pathlib import Path
import subprocess
import sys
import wave

import imageio_ffmpeg
import numpy as np

SR = 32000
TAU = 2 * np.pi
OUT = Path(__file__).resolve().parents[1] / 'game' / 'assets' / 'sound'
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
rng = np.random.default_rng(22799)


def seed(value):
    rng.bit_generator.state = np.random.PCG64(value).state


def time(seconds):
    return np.arange(round(seconds * SR)) / SR


def rms(y):
    return np.sqrt(np.mean(y * y))


def unit(y):
    return y / max(1e-8, rms(y))


def env(t, attack, decay, tail=.025):
    """Sharp but continuous onset, exponential decay, clean end."""
    return (-np.expm1(-t / attack) * np.exp(-t / decay)
            * np.minimum(1, (t[-1] - t) / tail))


def curve(t, *pairs):
    return np.interp(t, pairs[::2], pairs[1::2])


def glide(t, hz):
    """Phase in radians, with frequency given per sample."""
    if np.ndim(hz):
        return (TAU / SR) * np.cumsum(hz)
    return TAU * hz * t


def sway(t, speed, loop=False):
    """Smooth random modulation, optionally periodic."""
    n = max(2, round(len(t) * speed / SR))
    x = t * (n * SR / len(t))
    i = np.floor(x).astype(int)
    y = rng.normal(size=n + 1)
    if loop:
        y[-1] = y[0]
    return y[i] + (y[i+1] - y[i]) * (.5 - .5 * np.cos(np.pi * (x-i)))


def noise(t, center, spread=.6):
    """Gaussian spectrum in octaves, specified as energy per octave."""
    z = np.fft.rfft(rng.normal(size=len(t)))
    f = np.maximum(1, np.fft.rfftfreq(len(t), 1 / SR))
    z *= np.exp(-.5 * (np.log2(f / center) / spread) ** 2) / np.sqrt(f)
    z[0] = 0
    return unit(np.fft.irfft(z, len(t)))


def modes(t, partials, rise=.00055):
    """A bank of damped modes described by (Hz, amplitude, decay in s)."""
    y = np.zeros_like(t)
    for hz, gain, decay in partials:
        y += gain * np.sin(glide(t, hz) + rng.uniform(-.51, .51)) * env(t, rise, decay)
    return y


def put(y, at, hit, gain=1.):
    i = round(at * SR)
    n = min(len(hit), len(y)-i)
    if n > 0:
        y[i:i+n] += hit[:n] * gain


def strike(t, center, decay, spread=1.2, rise=.00045):
    return noise(t, center, spread) * env(t, rise, decay)


def room(y, length, wet, *, loop=False):
    """Convolve with sparse early reflections and a diffuse air-filtered tail."""
    t = time(length)
    impulse = (.39 * noise(t, 410, 1.35) * np.exp(-8 * t)
               + .62 * noise(t, 1200, 1.31) * np.exp(-2 * t)
               + .23 * noise(t, 4660, .85) * np.exp(-9 * t))
    impulse *= np.minimum(1, np.maximum(0, (t-.028) / .055)) * np.exp(-6 * t / length)
    impulse /= np.linalg.norm(impulse)
    for i, delay in enumerate((.022, .037, .056, .088, .121, .145)):
        impulse[round((delay + rng.uniform(-.006, .006)) * SR)] += .41 * (.83**i)
    n = len(y) if loop else 1 << (len(y) + len(impulse) - 1).bit_length()
    out = np.fft.irfft(np.fft.rfft(y, n) * np.fft.rfft(impulse, n), n)[:len(y)]
    return y + wet * out


def save(name, y, *, ogg=False, loop=False, quality=4., drive=.9):
    """Peak control with a soft knee. Runtime volumes are mixed in dB."""
    OUT.mkdir(exist_ok=True, parents=True)
    assert np.isfinite(y).all() and np.max(np.abs(y)) > 0, name
    y = y - y.mean(axis=0)
    if not loop:
        y[:20] *= np.linspace(0, 1, 20).reshape((-1,) + (1,)*(y.ndim-1))
        y[-760:] *= np.linspace(1, 0, 760).reshape((-1,) + (1,)*(y.ndim-1))
    y = .85 * np.tanh(y * drive / np.abs(y).max()) / np.tanh(drive)
    channels = 1 if y.ndim == 1 else y.shape[1]
    if ogg:
        path = OUT / (name + '.ogg')
        subprocess.run([FFMPEG, '-loglevel', 'error', '-y', '-f', 'f32le', '-ar',
                        str(SR), '-ac', str(channels), '-i', '-', '-c:a', 'libvorbis',
                        '-q:a', str(quality), '-fflags', '+bitexact', str(path)], input=y.astype('<f4').tobytes(),
                       check=True)
    else:
        path = OUT / (name + '.wav')
        with wave.open(str(path), 'wb') as f:
            f.setnchannels(channels)
            f.setframerate(SR)
            f.setsampwidth(2)
            f.writeframes(np.rint(y * 32767).astype('<i2').tobytes())
    print(f'{name:15} {len(y)/SR:6.2f} seconds  {20*np.log10(rms(y)):6.2f} dB RMS  '
          f'{path.stat().st_size/1024:7.1f} KiB', flush=True)


def wood(t, pitch=1.):
    """An impulse into a plank and the timber below it."""
    return (modes(t, [(pitch*f, a, d) for f, a, d in (
        (89, .9, .086), (141, .6, .069), (204, .8, .042), (284, .69, .068),
        (327, .32, .048), (523, .4, .035), (858, .21, .018), (1115, .16, .022),
        (1410, .21, .021), (1874, .10, .015))])
        + .42 * strike(t, 1550, .021) + .63 * strike(t, 354, .061, .83, .0028))


def scrape(t, strength):
    """Leather rasp with separate grit grains and several little stick slips."""
    grains = np.zeros_like(t)
    for _ in range(round(t[-1]*230)):
        grain = time(rng.uniform(.003, .009))
        put(grains, rng.uniform(0., t[-1]), strike(grain, rng.uniform(980, 7800), .002)
            * rng.uniform(.2, 1.))
    grit = noise(t, 2033, 1.6) * (.72 + .28 * sway(t, 77))
    return (grit + .6 * noise(t, 569, .62) + .8 * grains) * strength


def step(pitch, heavy=False):
    t = time(.72 if heavy else .37)
    y = .42 * wood(t, pitch)
    put(y, rng.uniform(.021, .043), wood(t, pitch*1.19), .25)
    y += .72 * strike(t, 80, .056, .46, .0034)
    y += .86 * scrape(t, env(t, .016, rng.uniform(.038, .063)))
    y *= 1-np.exp(-t/.0028)
    if heavy:
        y += 2.35 * strike(t, 76, .112, .43, .004)
        put(y, .084, wood(t, pitch*1.33), .62)
        put(y, .103, scrape(t, env(t, .013, .092)), .71)
        y += .48 * modes(t, [(63,.91,.14), (149,.71,.112), (231,.82,.091)], .008)
    return room(y, .61, .166)


def ferrule(t, pitch=1.):
    return (modes(t, [(pitch*f, a, d) for f,a,d in (
        (701,.57,.064), (1421,.34,.032), (1914,.4,.064), (2774,.32,.038),
        (3941,.29,.018), (4131,.23,.023), (5234,.1,.026), (7131,.11,.016))])
        + .54 * strike(t, 3514, .014, 1.27))


def bark():
    """A short bite into wood, with a second knock as the line takes weight."""
    seed(7819)
    t = time(.53)
    y = .69 * wood(t, 1.28) + .63 * strike(t, 2360, .011, .92)
    y += .36 * ferrule(t, .76)
    put(y, .028, wood(t, .86), .52)
    put(y, .034, scrape(t, env(t, .006, .037)), .45)
    # A few leaves shaken loose. Keep the tail short for quick recasts.
    for delay in (.063, .082, .12, .16):
        put(y, delay, strike(t, rng.uniform(3420, 5540), .034, .87, .012), .11)
    save('bark', room(y, .62, .15))


def whip(t, delay, length, weight=1.):
    u = t / length - delay / length
    # Different spectral bands break at different times in a passing wake.
    y = np.zeros_like(t)
    for center, amp, width, offset in ((4210,.17,.142,-.05),(1710,.34,.19,-.01),
                                        (659,.61,.172,.016),(274,.82,.208,.084),
                                        (122,1.,.265,.14),(65,weight,.246,.198)):
        y += amp * noise(t, center, .89) * np.exp(-((u-offset)/width)**2)
    return y * (1 - np.exp(-t/.006)) * (1. + sway(t, 67) * .082)


def rope():
    t = time(.36)
    y = .34 * ferrule(t, .9) + .13 * strike(t, 587, .025, 1.05)
    y += .23 * whip(t, .043, .123, .16)
    y += .34 * strike(t, 3101, .044, 1.31, .019)
    # The spindle unwinds quickly and leaves the sound of hemp rubbing through a ring.
    turn = glide(t, 161*np.exp(-t/.073) + 32)
    y += (.47+.31*np.sin(turn))*scrape(t, env(t,.008,.068))
    y += .21 * np.sin(glide(t, 1709*np.exp(-t/.061)+272+sway(t,170)*61)) * env(t,.021,.054)
    save('cast', room(y,.55,.12))

    t = time(.40)
    y = ferrule(t, .92) + .36 * strike(t, 722, .023) + .32 * strike(t, 2540, .022)
    put(y, .024, ferrule(t, 1.19), .57)
    y += .28 * whip(t,.052,.179,.18)
    y += .26 * np.sin(glide(t, 341*np.exp(-t/.038)+73)) * env(t,.0009,.063)
    y += .52 * scrape(t, env(t, .041,.067))
    save('release', room(y,.55,.10))

    t = time(1.605)
    pull = .44 * noise(t, 523, .74) + .58 * noise(t, 1705, 1.16)
    pulse = np.sin(t*TAU*74/1.605 + 1.8*sway(t,7.2,True))
    pull *= .79 + .12 * sway(t,36,True) + .23 * pulse
    for i in range(32):
        bit = time(.049)
        put(pull, (i+rng.uniform(.0,.09))*1.605/32., strike(bit,1935,.009,1.11),
            rng.uniform(.15,.36))
    save('winch', pull, loop=True, ogg=True)

    t = time(.51)
    y = np.zeros_like(t)
    for i in range(26):
        offset = .003 + .0041*i + .000297*i*i + rng.uniform(-.001,.001)
        bit = time(.038)
        put(y, offset, modes(bit, [(221,.36,.013), (443,.58,.008), (794,.22,.009),
                                   (951,.18,.011), (1357,.13,.006)]) +
            strike(bit,954,.006,.84)*.83, rng.uniform(.21,.62)*(1.-i/33.))
    y += .91 * scrape(t, env(t,.054,.109))
    f = glide(t, 99+63*np.sin(13*t)+3.7*sway(t,92))
    y += (.19*np.sin(f) + .13*np.sin(3*f) + .14*np.sin(4*f)) * env(t,.068,.129)
    y *= 1.-np.exp(-t/.026)
    save('strain', room(y,.49,.08))


def flyby():
    """Short approach over one shoulder. Leave room for the following hit."""
    seed(28371)
    t = time(.42)
    # Cloth stretches, then the air rolls lower as a body sweeps past.
    flutter = .81 + .13*sway(t, 44) + .06*np.sin(glide(t, 56+71*t))
    y = .55*noise(t, 2191, .82)*env(t, .009, .067)
    y += noise(t, 1210, .53)*env(t, .041, .095)
    y += .76*noise(t, 563, .62)*env(t, .065, .131)
    y += .38*whip(t, .176, .43, .23)
    y *= flutter
    # A strand of pitched air, heard even on small speakers.
    edge = glide(t, 699+677*t+22*sway(t, 73))
    y += (.29*np.sin(edge)+.09*np.sin(2.07*edge))*env(t,.048,.107)
    y += .12*scrape(t,env(t,.005,.09))
    save('flyby', room(y, .39, .13))


def combat():
    t = time(.74)
    y = .62 * whip(t,.093,.386,1.04) + .44 * whip(t,.161,.536,.86)
    y += .23 * strike(t, 2821, .139, 1.24, .027) + .22 * strike(t, 240, .133, .94, .038)
    put(y, .141, .19 * ferrule(t,.65))
    y += .46 * np.sin(glide(t, 41 + 101*np.exp(-t/.052))) * env(t, .013, .143)
    y += .37*scrape(t,env(t,.012,.146))
    y += .32*strike(t,941,.183,.74,.109)
    save('rush', room(y,.85,.21))

    t = time(.54)
    y = .37 * whip(t,.072,.287,.34) + ferrule(t, .73) * .34
    # Rising draw of metal, a location cue that precedes an opponent's attack.
    for j in [596, 1107, 1793, 2431]:
        y += (.152 if j<1450 else .077) * np.sin(glide(t, j * (.72 + .43*np.minimum(1,t/.236))
            + 17*sway(t,71))) * env(t,.086,.115)
    put(y, .111, ferrule(t,1.11), .36)
    y += .44 * strike(t,2859,.097,.72,.019)
    save('draw', room(y, .47, .13))

    t = time(.49)
    y = .86 * strike(t, 284, .047, 1.06) + .52 * strike(t, 997, .039)
    y += 1.1 * np.sin(glide(t, 69+208*np.exp(-t/.014))) * env(t,.001,.064)
    y += .36 * scrape(t,env(t,.004,.064))
    put(y, .028, .33 * ferrule(t, .65))
    save('bump', room(y,.63,.17))

    t = time(1.25)
    y = strike(t,110,.071,.76) * .96 + .61*strike(t,1204,.053,1.54)
    y += .69 * strike(t,3422,.022,1.2)
    y += 1.68 * np.sin(glide(t,47+147*np.exp(-t/.024))) * env(t,.00084,.13)
    put(y, .046, wood(t,.65), .52)
    put(y, .013, ferrule(t,.54), .7)
    y += .33 * whip(t,.067,.331,1.12)
    y += .72 * strike(t, 62, .185, .48, .029)
    put(y, .131, ferrule(t,.74), .21)
    for delay in (.069, .108, .146, .169, .202, .251, .322):
        put(y, delay, strike(time(.182),2480,.022,.92), .17 * np.exp(-delay/.18))
    save('blow', room(np.tanh(y*.72),1.3,.24), ogg=True, quality=5.)

    t = time(1.59)
    y = .29 * whip(t,.18,.474,.84) + .4 * strike(t, 60, .37, .24, .096)
    y += .44 * np.sin(glide(t,91*np.exp(-t/.132)+39)) * env(t,.028,.25)
    y += .082 * scrape(t, env(t,.032,.13))
    save('fall', room(y,1.54,.34), ogg=True)

    t = time(.86)
    y = .23 * whip(t,.161,.518,.42)
    put(y, .169, wood(t,.86), .15)
    put(y, .186, ferrule(t,.85), .19)
    y += .24 * strike(t,426,.164,.8,.013)
    y += .32 * strike(t,1962,.196,.91,.097)
    y += modes(t, [(293.66,.31,.24),(587.33,.17,.21),(881,.19,.17),
                   (1182,.17,.14),(1778,.13,.19)], .076)
    save('arrive', room(y,.78,.20), ogg=True)

    t = time(3.61)
    # A crossing sounds a suspended fifth with a lingering bronze resonance.
    y = .52*whip(t,.18,.571,1.1) + .43*strike(t, 91, .48, .62, .09)
    for d, base, strength in ((.096,146.83,.84),(.142,440.,.48),(.237,587.33,.28)):
        hit = modes(t, [(base*r, a, k) for r,a,k in [
            (1,.76,.62),(1.004,.53,.69),(2.,.43,.53),(2.49,.26,.214),
            (2.985,.32,.48),(4.07,.26,.21),(6.16,.18,.17),(7.92,.13,.19)]], .008)
        put(y,d,hit,strength)
    y += .061 * strike(t, 4250, .51, 1.2, .23)
    save('transit', np.column_stack([room(y, 2.9, .45) for _ in range(2)]), ogg=True)


def foley():
    seed(6778)
    for i,pitch in enumerate((.89, 1.01, .96, 1.087)):
        save('boot'+str(i+1), step(pitch))
    save('land', step(.855, True))
    t = time(.396)
    y = scrape(t, env(t,.023,.068)) + .63 * strike(t, 184,.031,.82, .013)
    put(y, .014, wood(t,1.18), .082)
    save('kick', room(y,.56,.095))
    t = time(.242)
    y = wood(t,1.63) * .23 + strike(t, 1510,.014,.84) * .31
    put(y,.016,ferrule(t,.89),.246)
    save('clasp', y)
    t = time(.169)
    save('leather', .5 * strike(t, 850,.016,1.15) + scrape(t, env(t,.002,.02)) * .45)
    rope()
    combat()
    # Pair leather movement with an unvoiced exhale on heavy landings or shoulder loads.
    t = time(.592)
    breath = .33*noise(t, 388, .37) + .29*noise(t, 719, .23)
    breath += .47*noise(t, 1481, .21) + .21*noise(t, 2880, .29)
    breath *= env(t, .018, .096)
    breath += (.53*noise(t, 514, .26) + .31*noise(t, 1032, .19)
               + .18*noise(t, 2661, .39)) * env(t, .146, .128)
    breath *= 1. + .097*sway(t, 32)
    save('breath', room(breath, .47, .105))
    # Delay the badge rattle by 78 ms to leave room for the impact thud.
    t = time(1.29)
    badge = np.zeros_like(t)
    for at, pitch, strength in ((.078,.83,.46),(.136,1.,.86)):
        sound = modes(t, [(f*pitch,a,k) for f,a,k in [
            (581,.41,.128),(876,.55,.148),(887,.32,.143),(1361,.27,.123),
            (1792,.19,.106),(2816,.28,.113),(3509,.23,.087),(4361,.13,.049),
            (6431,.11,.038)]], .0029)
        put(badge,at,sound + .31*strike(t,3021,.023,1.16),strength)
    save('badge', room(badge,1.28,.24), ogg=True, quality=5.)


def air(seconds, flight):
    t = time(seconds)
    # Share gust pressure across ears. Vary high-frequency timing as the gust passes.
    bass = noise(t, 67, .68)
    gust = sway(t, .81 if flight else .27, True)
    gust = 1 + .38*np.tanh(gust)
    if not flight:
        gust += .55*np.exp(-((t-9.4)/1.69)**2) + .47*np.exp(-((t-20.7)/2.94)**2)
    buffet = noise(t, 156, .88)
    wind = []
    for side in (-1, 1):
        left = np.roll(gust, side * round((.056 if flight else .295)*SR))
        y = bass * (.5 if flight else .38) * gust**2
        y += (.45*buffet+.2*noise(t, 236, .83)) * left**1.6
        y += .28*noise(t, 580, 1.1) * left * (1+.19*sway(t,2.1,True))
        y += .093*noise(t, 1620, .93) * left * (1+.26*sway(t,4.7,True))
        if flight:
            y += .39*noise(t, 456, .84) * left * (1+.16*sway(t,41,True))
            y += .178*noise(t, 1900, 1.2) * (.7+.3*sway(t,7.35,True))
        else:
            # A few stands of leaves hiss and part independently.
            for freq, amp, rate in ((950,.12,1.17),(2740,.14,1.61),(5310,.104,2.7)):
                y += amp*noise(t, freq, .62)*left * (1+.53*np.tanh(sway(t,rate,True)))
            for _ in range(34):
                v = time(rng.uniform(.27, .84))
                flick = noise(v, rng.uniform(2600, 5900), .96) * env(v,.063,.14)
                put(y, rng.uniform(.14,seconds-1.), flick*(.7+.36*sway(v,42)), rng.uniform(.09,.38))
        wind.append(y)
    return np.column_stack(wind)


def song(note):
    """Two-stage syrinx glissandi with an airy, slightly unstable onset."""
    dur, start, peak, end, amp, trill = note
    t = time(dur)
    x = t / dur
    voice = curve(x, 0,start, .45,peak, .75,.36*peak+.64*end, 1,end)
    flutter = TAU * trill*t + .12*sway(t,42)
    voice *= (1 + .009*sway(t,69) + (.048 if trill else .004)*np.sin(flutter))
    phase = glide(t, voice)
    y = np.sin(phase) + .092*np.sin(2*phase+.42) + .038*np.sin(3*phase)
    y += .102 * noise(t, peak, .18) + .051 * noise(t, peak*1.3, .78)
    swell = np.sin(np.pi*x)**.83
    return y * amp*swell*(.76+.24*np.sin(flutter+.6))


def calls():
    thrush = [
        (0., .161, 1618, 2518, 2230, .77, 0), (.186, .072, 2323, 2040, 1767, .62, 0),
        (.34, .169, 1982, 2851, 1791, .71, 28), (.53, .067, 2512, 2892, 1790, .41, 0),
        (.99, .177, 1484, 2275, 2117, .73, 0), (1.21,.088,2117,2175,1584,.69,0),
        (1.47,.249,2318,2731,1532,.58,23)]
    finch = [
        (0.,.112,2902,2416,3180,.61,0), (.11,.163,3217,2912,2116,.84,0),
        (.354,.129,2929,3616,2191,.66,0), (.633,.159,3017,2536,3487,.77,0),
        (.776,.203,3532,2920,2098,.82,38)]
    owl = [
        (0., .431, 326, 437, 391, .91, 0), (.63, .198, 354, 412, 370, .76, 0),
        (1.07,.712,330,401,338,.87,0)]
    for name, phrases in [('thrush',thrush), ('finch',finch), ('owl',owl)]:
        y = time(3.15) * 0
        for offset, *note in phrases:
            put(y,offset,song(note))
        put(y,.187, y.copy(), .173)
        put(y,.317, y.copy(), .092)
        save(name, room(y,1.65,.41), ogg=True, quality=3.)


def insects():
    t = time(14.31)
    ears = []
    for _ in range(2):
        y = noise(t,4651,.37)*(.02+.007*sway(t,3.,True))
        for center in [3083,4115,4703]:
            rate = rng.uniform(3.22,5.32)
            phrase = np.clip(sway(t,.9,True)+.54, 0., 1.)
            for j in range(int(rate*(t[-1]-.3))):
                at = .012 + j/rate + rng.uniform(-.008,.008)
                for k in range(4):
                    burst = time(rng.uniform(.013,.018))
                    phase = glide(burst, center*(.996+.03*burst/.018)+rng.normal(0,17))
                    wing = np.sin(phase)*np.maximum(0., np.sin(np.pi*burst/burst[-1]))**1.3
                    put(y,at+.023*k,wing,(.11 if center>4000 else .06)*phrase[int(at*SR)])
        ears.append(y)
    return np.column_stack(ears)


def wilds():
    seed(692)
    save('valley', air(26.4,False), ogg=True, loop=True, quality=3.)
    save('slipstream', air(6.3,True), ogg=True, loop=True, quality=3.)
    save('insects', insects(), ogg=True, loop=True, quality=2.)
    calls()


# Keep soundboard and bore resonances at fixed
# frequencies as pitch changes in both 6/8 arrangements.
def frequency(note):
    return 440. * 2 ** ((note - 69) / 12)


def body(hz, peaks):
    return .29 + sum(gain * np.exp(-.5*(np.log2(hz/f)/width)**2)
                     for f, gain, width in peaks)


CELLO = ((121,.72,.22), (217,.81,.18), (349,.98,.18), (550,.79,.43),
         (1110,.77,.33),(2230,.91,.25),(3470,.47,.26))
VIOL = ((293,.64,.14),(463,.96,.22),(702,.73,.25),(1045,.87,.37),
        (1690,.61,.18),(2510,1.13,.17),(3418,.86,.23))
BORE = ((205,.44,.31),(385,.67,.28),(642,1.02,.41),(1099,.52,.43),
        (1721,.31,.28))
LUTE = ((140,.77,.21),(259,.83,.21),(477,.69,.34),(839,.74,.29),
        (1336,.88,.27),(2380,.56,.26))


def bowed(note, seconds, voice='cello', touch=.57):
    """A pair of periodic wave tables interpolate under a changing bow or lip."""
    brass = voice == 'horn'
    viola = voice == 'viol'
    formant = BORE if brass else VIOL if viola else CELLO
    t = time(seconds + min(.27,seconds*.39))
    hz = frequency(note+rng.normal(0,.031))
    x = t/seconds
    # Vary brightness and pitch on slow attacks. Keep vibrato slight on short strokes.
    attack = min(seconds*.32, (.145 if brass else .108)*(1.35-touch))
    vibrato = (.024 if brass else .103) * np.sin(
        TAU * t * rng.uniform(4.63,5.52)+sway(t,2.4)*.53+rng.uniform(-2,2))
    pitch = ((-.12 if brass else rng.uniform(-.28,-.11))*np.exp(-t/(attack*.73))
             + .032*sway(t,3.7) + .007*sway(t,59)
             + vibrato*np.minimum(1.,t/.53)*(.82+.16*sway(t,3.52)))
    phase = glide(t, hz*2**(pitch/12))
    wave_x = (phase / TAU) % 1.
    levels = []
    phases = []
    for partial in range(1, min(53, int(10900/hz))):
        f = partial*hz
        amount = body(f, formant) * rng.uniform(.92,1.08)
        if brass:
            amount *= partial**(-1.37) * (.72 if partial%2 else 1.)
        else:
            nodal = abs(np.sin(partial * rng.uniform(.230,.271)))
            amount *= (.31+.69*nodal)/partial**1.09
        levels.append(amount)
        phases.append(np.sin(partial*TAU*np.arange(768)/768+rng.uniform(-.84,.84)))
    tables = np.array(phases)
    level = np.array(levels)
    pivot = hz*np.arange(1,len(level)+1)
    dark = (level*np.exp(-pivot/(840 if brass else 1630))) @ tables
    bright = (level*np.exp(-pivot/(2010 if brass else 7180))) @ tables
    # Vary bowed harmonics independently with bow pressure and contact point.
    pressure = (level*np.minimum(1.,pivot/1510)*rng.normal(size=len(level))
                * np.exp(-pivot/5340)) @ tables
    indices = np.arange(769) / 768
    a = np.interp(wave_x,indices,np.append(dark,dark[0]))
    b = np.interp(wave_x,indices,np.append(bright,bright[0]))
    r = np.interp(wave_x,indices,np.append(pressure,pressure[0]))
    energy = np.clip(.62*touch+.11 + .152*sway(t,4.76)
                     + .26*np.sin(np.minimum(1.,x)*np.pi)-.36*np.maximum(0.,x-.46),0.,1.)
    y = unit(a + (b-a) * energy + r * (.38*sway(t, 3.6)))
    friction = noise(t,1830 if brass else 2955,1.16)
    y += ((.034 if brass else .066) + .15*np.exp(-t/(attack*.69))) * friction
    y += .014 * sway(t,134) * y
    release = np.clip((t[-1]-t)/(t[-1]-.88*seconds),0.,1.)
    bow = np.maximum(0.,1. - np.exp(-t/(attack*.48)))**1.63
    arch = .66 + .31*np.sin(np.pi*np.clip(x,0.,1.))**.7
    return y * bow * arch * release**1.33 * (.65+.45*energy)


def pluck(note, duration, gut=True):
    """Dispersive pluck with different pick positions, release and body bloom."""
    hz = frequency(note+rng.normal(0,.019))
    t = time(min(duration+.61, 2.53))
    pluck_at = rng.uniform(.174, .281)
    base = glide(t, hz*(1.+.006*np.exp(-t/.029)+.0004*sway(t,16)))
    y = np.zeros_like(t)
    for h in range(1, min(24, int(10500/hz))):
        strength = np.sin(h*np.pi*pluck_at)/h**1.37
        strength *= body(h*hz,LUTE if gut else CELLO)
        strength *= rng.uniform(.85,1.15)
        damping = ((.462 if gut else .207) * (220/hz)**.24
                   / (1+.067*h+.00076*h**2) * rng.uniform(.87,1.12))
        partial = h*np.sqrt(1+.000093*h*h)
        angle = partial*base+rng.uniform(-.7,.7)
        # The lightly detuned second course rings a moment after the first.
        string = np.sin(angle)
        if gut and h < 10:
            string += .42*np.sin(angle*1.00173-.17*h) * (1-np.exp(-t/.013))
        y += strength * string * env(t,.0033,damping)
    y /= np.maximum(.001,rms(y[:round(.06*SR)]))
    y += (.36 if gut else .31)*strike(t,2143 if gut else 874,.014,.94,.0009)
    y += .254 * modes(t, [(141,.73,.06),(308,.6,.036),(555,.51,.03),(803,.31,.029)])
    y *= np.minimum(1.,np.maximum(0.,(duration+.11-t)/.11))
    return y


def drum(tone, pitch):
    if tone in ('low','frame'):
        t = time(1.23)
        low = tone == 'low'
        root = (55 if low else 111)*pitch
        y = np.zeros_like(t)
        for r, a, d in [(1,1,.192), (1.52,.53,.136), (2.09,.35,.118), (2.63,.23,.116),
                        (3.74,.24,.069), (4.17,.19,.092), (5.87,.13,.083), (8.1,.12,.045)]:
            y += a*np.sin(glide(t,root*r*(1+.51*np.exp(-t/.019))))*env(t,.0018,d)
        y += (.24 if low else .37)*strike(t,472,.041,.98,.001)
        y += (.16 if low else .35)*strike(t,2145,.024,1.3)
        y += .23*strike(t,root,.141,.54,.002)
        return np.tanh(y)
    if tone == 'rim':
        t = time(.28)
        y = .72*modes(t,[(p*pitch,a,d) for p,a,d in
                         [(467,1.2,.035),(778,.68,.031),(1163,.79,.026),(1521,.63,.027),
                          (2346,.48,.016),(3550,.37,.015)]])
        return y + .49 * strike(t,2590,.014,1.21)
    t = time(.24)
    return scrape(t,env(t,.018,.037))*1.14


class Score:
    def __init__(self, bars, pulse, loop=True):
        self.unit = 60 / (pulse * 3)
        self.duration = bars * 6 * self.unit
        self.y = np.zeros((round(SR*self.duration), 2))
        self.loop = loop
        self._pluck = {}
        self._percussion = {
            name: [drum(name, rng.uniform(.949,1.067)) for _ in range(7)]
            for name in ('low', 'frame', 'rim', 'brush')
        }

    def place(self, beat, mono, level, pan, drift=.009):
        angle = (1+pan)*np.pi/4
        # Push the ensemble through midphrase and ease into the last note.
        push = .038*np.sin(beat*TAU/24) - .017*np.sin(beat*TAU/48)
        when = max(0.,beat*self.unit + push + rng.normal(0,drift))
        for channel, gain in enumerate([np.cos(angle), np.sin(angle)]):
            put(self.y[:,channel], when, mono, gain*level)
            if self.loop:
                tail = len(self.y)-round(when*SR)
                if tail < len(mono):
                    put(self.y[:,channel],0.,mono[tail:],gain*level)

    def bow(self, beat, note, count, level, voice='cello', pan=-.27, touch=.63):
        seconds = count * self.unit * rng.uniform(.952, 1.052)
        self.place(beat,bowed(note,seconds,voice,touch),level*rng.uniform(.94,1.06),pan,.017)

    def section(self, beat, note, count, level, high=False, touch=.56):
        # Three independently fingered desks, shared pitch with opposite pan.
        for pan, detune in [(-.57,-.036),(-.08,.011),(.49,.033)]:
            self.bow(beat,note+detune,count,level*.514,'viol' if high else 'cello',pan,touch)

    def pick(self, beat, note, count, level, pan=.31, gut=True):
        # Reuse a handful of alternate plucks on ostinatos.
        key = note, count, gut, rng.integers(0,4)
        if key not in self._pluck:
            self._pluck[key] = pluck(note,count*self.unit,gut)
        self.place(beat,self._pluck[key],level*rng.uniform(.74,.93),pan,.012)

    def hit(self, beat, name, level):
        pan = {'low':0.,'frame':-.26,'rim':.29,'brush':.48}[name]
        strength = level * (1.37 if name=='low' else 1.16)
        self.place(beat,self._percussion[name][rng.integers(0,7)],strength,pan,.006)

    def save(self, name, wet):
        dry = self.y
        # Share early reflections. Circular convolution carries the ringing chord into bar one.
        for channel in (0,1):
            self.y[:,channel] = room(dry[:,channel],2.69,wet,loop=self.loop)
        save(name, self.y, loop=self.loop, ogg=True, quality=4.5, drive=1.34)


# Each chord spells the bass and hand position on a lightly strummed lute.
CHORD = {
    'd': (38,50,57,62,65,69),  # D minor
    's': (38,50,57,62,64,69),  # suspended
    'g': (43,50,58,62,67,70),
    'G': (43,50,59,62,67,71),
    'a': (33,52,57,60,64,69),
    'f': (41,48,57,60,65,69),
    'b': (34,53,58,62,65,70),
    'c': (36,48,55,60,64,67),
}


# Open fifth, minor third, then home. Each entry gives eighth-note offset, MIDI key,
# duration and stress.
CALL = [(0,62,2.65,.74), (3,69,3.56,1.), (7,67,.81,.81), (8,65,1.7,.94),
        (10,64,.89,.68), (11,62,4.24,.88), (16,57,1.68,.71),
        (18,60,2.83,.86), (21,62,1.88,.84)]
REPLY = [(0,62,2.53,.73), (3,69,1.7,.87), (5,72,.91,.84), (6,74,3.28,1.),
         (10,72,.81,.67), (11,69,2.9,.94), (14,67,.87,.74),
         (15,65,2.6,.86), (18,64,2.59,.77), (21,62,2.2,.76)]
TURN = [(0,65,3.9,.9), (4,67,1.36,.73), (6,69,1.68,.82), (8,72,.88,.93),
        (9,71,3.68,.99), (13,69,1.62,.74), (15,67,2.1,.89),
        (18,64,1.5,.72), (20,60,2.8,.9)]


def phrase(score, bar, notes, voice, weight, transpose=0):
    for offset,note,duration,stress in notes:
        at = bar*6 + offset
        if voice == 'pick':
            score.pick(at,note+transpose, duration+1.1, weight*stress, -.42)
        elif voice == 'section':
            score.section(at,note+transpose, duration, weight*stress,True,.82)
        else:
            score.bow(at,note+transpose,duration,weight*stress,voice,.13 if voice=='horn' else -.24,.75)


def ridge():
    seed(1778)
    s = Score(24,72)
    chords = 'dsbc' 'dsgc' 'fGca' 'dbgc' 'fbca' 'dsbs'
    for i,c in enumerate(chords):
        root, *strings = CHORD[c]
        at = i*6
        # A free, lightly brushed thumb pattern interrupted by wide rests.
        if i%4 != 3:
            s.pick(at,root,5.8,.76,-.14)
            s.pick(at+.091,strings[1],4.1,.59,.19)
        pattern = [[(2,2),(3,3),(5,4)], [(1,0),(3,2),(4,1)], [(2,3),(4,2)], [(0,0),(1,1),(3,3)]][i%4]
        for o,j in pattern:
            s.pick(at+o,strings[j],3.41, .41 if i<16 else .54)
        if i%2==0:
            s.section(at,root,6.92,.149,False,.28)
            s.section(at+.3,strings[1],10.9,.078,True,.27)
        elif i<20:
            s.bow(at,root,5.11,.193,'cello',-.14,.23)
        if 8 <= i < 19:
            s.hit(at,'low',.46)
            s.hit(at+3.,'brush',.247)
            if i%2:
                s.hit(at+4.98,'frame',.24)
    phrase(s,0,CALL,'pick',.81)
    phrase(s,4,CALL,'horn',.33,-12)
    phrase(s,8,TURN,'viol',.245)
    phrase(s,12,REPLY,'horn',.30,-12)
    phrase(s,16,CALL,'cello',.29,-12)
    phrase(s,20,CALL[:6],'pick',.631)
    s.save('ridge',.44)


def hunt():
    seed(2987)
    s = Score(64,96)
    chords = ('dsbc' 'dsga' 'dsbc' 'fbca' 'fGca' 'dbgc' 'dsbc' 'fbga'
              'dsbc' 'fgca' 'fGca' 'dsgc' 'dsbc' 'fbca' 'fGca' 'dsba')
    for i,key in enumerate(chords):
        at = i*6
        root,*strings = CHORD[key]
        chapter = i//8
        force = [.71,.89,.83,.66,.41,.77,1.,.84][chapter]
        if i%8==7:
            force *= .81
        if i%16!=15:
            s.hit(at,'low',1.22*force)
            s.hit(at+.069,'frame',.52*force)
        if chapter != 4:
            s.hit(at+3,'frame',.88*force)
            if i%4 in (0,2):
                s.hit(at+5.,'low',.71*force)
                s.hit(at+4.,'brush',.43*force)
            elif i%4==1:
                s.hit(at+1.98,'frame',.37*force)
                s.hit(at+4.46,'rim',.17*force)
            else:
                s.hit(at+2.,'rim',.36*force)
                if i%8==3:
                    s.hit(at+5.,'frame',.41*force)
                    s.hit(at+5.53,'frame',.28*force)
            if chapter in (1,2,5,6,7):
                for p in (1.,2.1,4.,5.18):
                    s.hit(at+p,'brush',force * (.37 if p<3. or p>5. else .57))
                s.hit(at+2.55,'low',.61*force)
        # Alternating arco bass attacks and muted low pizzicato.
        if chapter in (3,4):
            s.section(at,root,5.7,.214,False,.43)
        else:
            s.bow(at,root,1.83,.39*force,'cello',-.18,.82)
            s.pick(at+2,root+12,1.,.32*force,-.32,False)
            s.bow(at+3,root,1.58,.34*force,'cello',-.25,.77)
            if i%8 != 7:
                s.pick(at+5,root,1.,.48*force,-.31,False)
        if chapter in (1,2,5,6):
            s.section(at+.07, strings[1],5.66,.143,True,.65)
            s.bow(at,root+12,4.81,.109,'cello',.36)
        if chapter in (3,4,7):
            pattern = ((0,0),(2,1),(3,3),(5,2))
        elif i%2==0:
            pattern = ((0,0),(1,1),(2,2),(3,3),(4,2),(5,1))
        else:
            pattern = ((0,0),(1,1),(2,3),(3,2),(4.5,1))
        for j,(mark,k) in enumerate(pattern):
            s.pick(at+mark,strings[k],2.41,(.57 if j%3==0 else .37)*(.53+.52*force),.35)
        if i in [7,15,31,47,55,63]:
            swell = whip(time(1.7),.931,.983,.32)
            s.place(at+1.44,swell,.119,.05)
    phrase(s,0,CALL,'horn',.41,-12)
    phrase(s,4,REPLY,'viol',.32)
    phrase(s,8,CALL,'section',.39)
    phrase(s,12,REPLY,'horn',.42,-12)
    phrase(s,16,TURN,'section',.43)
    phrase(s,20,REPLY,'viol',.34)
    phrase(s,24,CALL,'cello',.339,-12)
    phrase(s,28,REPLY,'pick',.92)
    phrase(s,32,CALL[:6],'pick',.74)
    phrase(s,36,TURN,'horn',.29,-12)
    phrase(s,40,TURN,'viol',.34)
    phrase(s,44,REPLY,'horn',.414,-12)
    phrase(s,48,CALL,'section',.49)
    phrase(s,48,CALL,'horn',.316,-12)
    phrase(s,52,REPLY,'section',.47)
    phrase(s,56,TURN,'section',.429)
    phrase(s,60,CALL[:6],'horn',.41,-12)
    s.save('hunt',.303)


def end():
    seed(13817)
    for won in [True,False]:
        s = Score(6,81, False)
        root = 38 if won else 34
        s.hit(0,'low',.92)
        s.hit(0,'frame',.59)
        s.section(0,root,11.8,.264)
        s.section(.07,57 if won else 53,11.,.185,True)
        if won:
            phrase(s,0,[(0,62,2.65,.78),(3,69,1.73,.91),(5,72,.85,.84),
                        (6,74,7.24,1.)],'horn',.382,-12)
            s.hit(5,'frame',.61)
            s.hit(6,'low',1.08)
            s.section(6,50,9.,.229)
            s.section(6,66,8.8,.174,True)
            s.section(6,69,8.8,.164,True)
        else:
            phrase(s,0,[(0,65,4.72,.88),(5,64,3.47,.86),(9,62,6.31,.77)],'cello',.34,-12)
            s.section(9,38,7.68,.234)
        for i, key in enumerate([50,57,62,69,74] if won else [46,53,57,62,57]):
            s.pick(i*1.51,key,6.,.75)
        s.save('summit' if won else 'return',.426)


def effort(t, pitch):
    """A clipped grunt that turns into escaping breath as the glottis opens."""
    breath = noise(t, 533, .37) + .68*noise(t, 1191, .25) + .52*noise(t, 2490, .23)
    hz = pitch*(.83+.41*np.exp(-t/.064)+.037*sway(t, 65))
    phi = glide(t, hz)
    voice = np.zeros_like(t)
    for i in range(1, 22):
        gain = body(hz*i, ((606,1.24,.23), (1110,.98,.17), (2351,.65,.12)))
        voice += gain * np.sin(phi*i+rng.uniform(-.42,.42))/i**.79
    air = np.minimum(1., t*7.)
    return (voice*(1.-air) + breath*(.19+.29*air))*env(t,.014,.105)


def points():
    # Combine skin, clothing and metal into one short voice per surface.
    seed(43628)
    for name, low, weight, pitch in [('planted',56,1.45,153), ('sweep',77,1.21,183),
                                     ('shoulder',67,1.76,127), ('counter',86,.98,138)]:
        t = time(.96)
        y = weight*np.sin(glide(t, low+188*np.exp(-t/.015)))*env(t,.0011,.103)
        y += strike(t, 102, .081, .63, .003) + .63*strike(t, 1103, .036, 1.39)
        y += .47*strike(t, 3390, .014, 1.16)
        put(y, .063 if name=='counter' else .037, effort(t, pitch), 1.61 if name=='counter' else 1.06)
        if name == 'planted':
            # Boot striking the board, and loose links tapping against it.
            put(y,.011,wood(t,.84),.62)
            put(y,.047,wood(t,.58),.35)
            put(y,.073,ferrule(t,.81),.48)
            put(y,.126,ferrule(t,.69),.19)
            y += .43*scrape(t,env(t,.004,.067))
        elif name == 'sweep':
            # The rope absorbs the shock. Sound one ring, a scarf snap and passing air.
            y += .38*whip(t,.073,.367,.72)
            put(y,.015,ferrule(t,1.16),.74)
            put(y,.061,modes(t,[(294,.46,.132),(442,.36,.111),(884,.22,.092),
                                 (1483,.25,.079),(1952,.31,.041)]),.92)
            put(y,.1,scrape(t,env(t,.002,.034)),.48)
        elif name == 'shoulder':
            # Compressed leather, a blunt shoulder and two quieter buckles.
            y += .88*strike(t, 263, .051, .79, .0024)
            put(y,.019,strike(t, 736, .043, .83),.72)
            put(y,.034,ferrule(t,.59),.55)
            put(y,.083,ferrule(t,.93),.35)
            put(y,.108,whip(t,.043,.243,.5),.19)
        else:
            # Put breath between glove sounds and the buckle off the downbeat.
            y += .87*scrape(t,env(t,.003,.045))
            put(y,.042,wood(t,1.18),.42)
            put(y,.052,strike(t,63,.134,.57,.008),1.09)
            put(y,.145,ferrule(t,1.13),.41)
            put(y,.173,ferrule(t,.91),.17)
        save(name, room(np.tanh(y*.65), .93, .19), ogg=True, quality=5.)

    # Use an open fifth for the last hit. Save the D-major third for the victory brass.
    t = time(1.83)
    y = np.zeros_like(t)
    put(y,.072,ferrule(t,.83),.19)
    put(y,.104,modes(t,[(293.66,.53,.306),(443,.29,.225),(881,.41,.232),
                         (891,.18,.17),(1447,.19,.20),(2617,.17,.086)]),.94)
    put(y,.122,pluck(50,.93),.41)
    put(y,.207,pluck(57,.72),.33)
    put(y,.273,pluck(62,.85),.25)
    put(y,.152,bowed(57,1.16,'horn',.72),.24)
    put(y,.341,bowed(62,1.04,'viol',.58),.32)
    save('resolve', np.column_stack([room(y,1.37,.37) for _ in range(2)]), ogg=True)


if __name__ == '__main__':
    jobs = {f.__name__: f for f in (foley, bark, flyby, points, wilds, ridge, hunt, end)}
    for target in sys.argv[1:] or jobs:
        jobs[target]()
