module storyboard_editor::osu::storyboard;
import std::math;

fn float easeAtTime(long startTime, long endTime, long currentTime, float startValue, float endValue, Easing easing) {
    if (currentTime <= startTime) return startValue;
    if (currentTime >= endTime) return endValue;

    float timeEase = easeTimeProgress(startTime, endTime, currentTime, easing);
    return startValue + ((endValue - startValue) * timeEase);
}

fn float easeTimeProgress(long startTime, long endTime, long currentTime, Easing easing) {
    assert(currentTime >= startTime && currentTime <= endTime);
    if (startTime == endTime) return 1f;

    return ease((float)((double)(currentTime - startTime) / (double)(endTime - startTime)), easing);
}

fn float ease(float value, Easing easing) {
    switch (easing) {
        case LINEAR:
            return value;
        case IN:
            nextcase Easing.QUAD_IN;
        case OUT:
            nextcase Easing.QUAD_OUT;
        case QUAD_IN:
            return quadEase(value);
        case QUAD_OUT:
            return reverseEase(&quadEase, value);
        case QUAD_IN_OUT:
            return asInOut(&quadEase, value);
        case CUBIC_IN:
            return cubicEase(value);
        case CUBIC_OUT:
            return reverseEase(&cubicEase, value);
        case CUBIC_IN_OUT:
            return asInOut(&cubicEase, value);
        case QUART_IN:
            return quartEase(value);
        case QUART_OUT:
            return reverseEase(&quartEase, value);
        case QUART_IN_OUT:
            return asInOut(&quartEase, value);
        case QUINT_IN:
            return quintEase(value);
        case QUINT_OUT:
            return reverseEase(&quintEase, value);
        case QUINT_IN_OUT:
            return asInOut(&quintEase, value);
        case SINE_IN:
            return sineEase(value);
        case SINE_OUT:
            return reverseEase(&sineEase, value);
        case SINE_IN_OUT:
            return asInOut(&sineEase, value);
        case EXPO_IN:
            return expoEase(value);
        case EXPO_OUT:
            return reverseEase(&expoEase, value);
        case EXPO_IN_OUT:
            return asInOut(&expoEase, value);
        case CIRC_IN:
            return circEase(value);
        case CIRC_OUT:
            return reverseEase(&circEase, value);
        case CIRC_IN_OUT:
            return asInOut(&circEase, value);
        case ELASTIC_IN:
            return elasticEase(value);
        case ELASTIC_OUT:
            return elasticOutEase(value);
        case ELASTIC_HALF_OUT:
            return elasticHalfOutEase(value);
        case ELASTIC_QUARTER_OUT:
            return elasticQuarterOutEase(value);
        case ELASTIC_IN_OUT:
            return asInOut(&elasticEase, value);
        case BACK_IN:
            return backEase(value);
        case BACK_OUT:
            return reverseEase(&backEase, value);
        case BACK_IN_OUT:
            return asInOut(&backInOutEase, value);
        case BOUNCE_IN:
            return bounceEase(value);
        case BOUNCE_OUT:
            return bounceOutEase(value);
        case BOUNCE_IN_OUT:
            return asInOut(&bounceEase, value);
    }
}

alias EaseFunction = fn float(float value);

fn float reverseEase(EaseFunction func, float value) => 1 - func(1 - value);
fn float asInOut(EaseFunction func, float value) => 0.5f * (value < 0.5f ? func(2 * value) : (2 - func(2 - 2 * value)));

fn float linearEase(float value) => value;
fn float quadEase(float value) => value * value;
fn float cubicEase(float value) => value * value * value;
fn float quartEase(float value) => value * value * value * value;
fn float quintEase(float value) => value * value * value * value * value;
fn float sineEase(float value) => 1 - math::cos(value * (float)math::PI / 2);
fn float expoEase(float value) => math::pow(2f, 10 * (value - 1));
fn float circEase(float value) => 1 - math::sqrt(1 - value * value);
fn float backEase(float value) => value * value * ((1.70158f + 1) * value - 1.70158f);
fn float backInOutEase(float value) => value * value * ((1.70158f * 1.525f + 1) * value - 1.70158f * 1.525f);
fn float elasticEase(float value) => reverseEase(&elasticOutEase, value);
fn float elasticOutEase(float value) => math::pow(2f, -10 * value) * math::sin((value - 0.075f) * (2 * (float)math::PI) / 0.3f) + 1;
fn float elasticHalfOutEase(
    float value
) => math::pow(2f, -10 * value) * math::sin((0.5f * value - 0.075f) * (2 * (float)math::PI) / 0.3f) + 1;
fn float elasticQuarterOutEase(
    float value
) => math::pow(2f, -10 * value) * math::sin((0.25f * value - 0.075f) * (2 * (float)math::PI) / 0.3f) + 1;
fn float bounceEase(float value) => reverseEase(&bounceOutEase, value);
fn float bounceOutEase(float value) {
    if (value < 1 / 2.75f) {
        return 7.5625f * value * value;
    }
    if (value < 2 / 2.75f) {
        value -= 1.5f / 2.75f;
        return 7.5625f * value * value + 0.75f;
    }
    if (value < 2.5f / 2.75f) {
        value -= 2.25f / 2.75f;
        return 7.5625f * value * value + 0.9375f;
    }
    value -= 2.625f / 2.75f;
    return 7.5625f * value * value + 0.984375f;
}
