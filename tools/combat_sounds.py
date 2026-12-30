import numpy as np

from soundtrack import TAU, env, ferrule, glide, modes, noise, put, rng, room, save
from soundtrack import scrape, seed, strike, sway, time, whip, wood


def rifle():
    seed(49071)
    t = time(.47)
    for i in range(3):
        shock = np.sin(glide(t, 93 + 372 * np.exp(-t / .0055))) * env(t, .00035, .040)
        blast = .74 * strike(t, 202, .041, .85) + .57 * strike(t, 846, .025, 1.51)
        blast += .53 * strike(t, 4310, .008, .83) + .47 * strike(t, 389, .012, .5)
        y = np.tanh(1.59 * (shock + blast))
        put(y, .027, ferrule(t, .68 + .04*i), .22)
        put(y, .058, wood(t, 1.91), .23)
        put(y, .073, ferrule(t, 1.1), .14)
        for at, gain in ((.048, .28), (.095, .19), (.141, .106), (.206, .065)):
            put(y, at + rng.uniform(-.007, .007), strike(t, 700, .04, 1.15, .0025), gain)
        save(f'rifle{i+1}', room(y, .54, .24), drive=1.42)


def reloads():
    seed(37711)
    t = time(.31)
    for name, pitch, delay, slide, thud in (
            ('empty', 1.21, .025, .0, .12), ('magazine_out', .82, .043, .078, .41),
            ('retrieve', .69, .106, .117, .46), ('seat', 1.07, .016, .026, 1.19),
            ('bolt', 1.31, .052, .045, .86)):
        y = ferrule(t, pitch) * (.18 if name == 'retrieve' else .64)
        if slide:
            put(y, .008, scrape(t, env(t, .008, slide*.55)), .46 if name == 'retrieve' else .27)
        put(y, delay, ferrule(t, .73*pitch), .49)
        put(y, delay, wood(t, pitch*1.76), thud)
        if name == 'bolt':
            put(y, .064, strike(t, 2917, .007, .63), .67)
            put(y, .075, ferrule(t, .57), .35)
        save(name, room(y, .39, .11))


def laser():
    seed(45365)
    t = time(1.)
    pulse = np.sin(t*TAU*58 + .32*np.sin(t*TAU*7))
    hum = np.sin(t*TAU*157 + .53*pulse)
    arc = np.sin(t*TAU*867 + 3.3*hum + .46*np.sin(t*TAU*19))
    y = .31*arc + .52*hum + .23*np.sin(t*TAU*2671 + 3.9*arc)
    y += noise(t, 1370, 1.06)*(.28 + .057*sway(t, 42, loop=True))
    y += .13*noise(t, 3400, .68) + .22*noise(t, 181, .53)
    y *= 1. + .28*pulse + .09*np.cos(t*TAU*13)
    seam = np.argmin(abs(y) + abs(np.roll(y, 1)))
    save('beam', np.roll(y, -seam), loop=True)

    t = time(.36)
    for name, initial, slope, rate, tail in (
            ('laser_start', 1072, -917, .028, .068),
            ('laser_stop', 98, 1121, .054, .062),
            ('laser_ready', 1674, -1226, .032, .062)):
        phase = glide(t, initial + slope*np.exp(-t/rate))
        y = np.sin(phase + .83*np.sin(phase*1.87)) * env(t, .002, tail)
        y += .53 * strike(t, 1840, .026) + .57 * strike(t, 387, .067, .6)
        if name == 'laser_ready':
            y *= .41
            put(y, .038, ferrule(t, 1.16), .38)
        save(name, room(y, .42, .12))
    alert = np.sin(glide(t, 384 + 1305*np.exp(-t/.014))) * env(t, .002, .014)
    alert += strike(t, 1322, .012, .51) * .31
    y = alert.copy()
    put(y, .085, alert)
    save('laser_low', y)


def blades():
    seed(8451)
    t = time(.49)
    for name, delay, length, bass in (('light', .039, .167, .42), ('heavy', .063, .257, 1.32)):
        y = whip(t, delay, length, bass)
        air = glide(t, 178 + 348 / (1 + np.exp((t - delay) / .018)))
        y += .34*np.sin(air)*np.exp(-((t-delay-.013)/.043)**2)
        put(y, delay*.5, ferrule(t, 1.19), .22)
        put(y, 2*delay, scrape(t, env(t, .019, .042)), .35)
        save(name, room(y, .4, .12))
    t = time(.62)
    y = modes(t, [(503, .38, .067), (1399, .69, .092), (1741, .58, .071),
                  (2719, .46, .126), (2840, .39, .161), (4695, .21, .103)])
    put(y, .014, ferrule(t, 1.33), .46)
    y += .72*strike(t, 2656, .026) + .63*strike(t, 325, .042)
    put(y, .019, scrape(t, env(t, .009, .037)), .35)
    save('guard', room(y, .58, .21))


def impacts():
    seed(47155)
    t = time(.36)
    for name, pitch in (('flesh', 1.), ('head', 1.64)):
        y = np.sin(glide(t, 82 + pitch*206*np.exp(-t/.009))) * env(t, .001, .054)
        y += .76*strike(t, 213, .046, .65) + .39*strike(t, 967, .023)
        y += .64*strike(t, 1491*pitch, .008, .91)
        for i in range(7):
            put(y, .007 + i*.005, strike(t, rng.uniform(1421, 3272), .005), .19)
        if name == 'head':
            put(y, .006, ferrule(t, 1.18), .58)
            put(y, .017, strike(t, 2447, .013, .23), .29)
        save(name, room(y, .38, .08), drive=1.38)
    y = .71*wood(t, 1.87) + strike(t, 2708, .014, 1.)
    for delay in (.017, .029, .051, .076, .088):
        put(y, delay, strike(t, rng.uniform(1800, 4400), .009), .28)
    save('splinter', room(y, .46, .18))
    y = strike(t, 3912, .016, .94) + .69 * ferrule(t, .87)
    y += .44*np.sin(glide(t, 930 + 2110*np.exp(-t/.038)))*env(t, .009, .047)
    put(y, .016, ferrule(t, 1.28), .37)
    save('spark', room(y, .42, .16))
    y = (.56*noise(t, 4212, .68) + .25*noise(t, 891, .78))*env(t, .002, .048)
    for delay in (.0, .017, .029, .059):
        put(y, delay, strike(t, rng.uniform(2400, 6420), .004), .81)
    save('scorch', y)


if __name__ == '__main__':
    rifle()
    reloads()
    laser()
    blades()
    impacts()
