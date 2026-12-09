//! The ICU4X oracle of icu4s (overnight T28). One mode per comparison, the first argument; the input on standard input,
//! one case on each line, the output the input line, a tab, and the result:
//!     arithmetic   the lines of Verification/calendar_arithmetic_cases.py: "A <calendar> <julian day> <years> <months>
//!                  <weeks> <days>" (Date::try_added_with_options, constrain) and "U <calendar> <julian day> <other>"
//!                  (try_until_with_options, years as the largest unit); the output as `icu4s-verify
//!                  calendar-arithmetic` writes it
//!     decimal      "<number>\t<operations>": the operations of ICU4X's tests of Decimal ("round_with_mode -1 HalfCeil",
//!                  "pad_start 4"), "|" between them; the output the number's text
//!     fieldsets <field sets file> <calendar>   standard input: one locale on each line; for each field set of
//!                  Verification/fieldset-cases.txt, the pattern of DateTimeFormatter for 2025-01-05 14:07:09.25 UTC
//!                  ("locale, calendar, field set, pattern", as `icu4s-verify fieldset-patterns`): without a zone the
//!                  local time 14:07:09.25; with a zone the instant in that zone, and then also the text and the
//!                  text of the zone alone

use std::io::{self, BufRead, Write};

use fixed_decimal::{Decimal, RoundingIncrement, SignDisplay, SignedRoundingMode, UnsignedRoundingMode};
use icu_calendar::cal::AnyCalendarKind;
use icu_calendar::options::{DateAddOptions, DateDifferenceOptions, DateDurationUnit, Overflow};
use icu_calendar::types::{DateDuration, RataDie};
use icu_calendar::{AnyCalendar, Date, Iso, Ref};
use icu_datetime::fieldsets::builder::{DateFields, FieldSetBuilder};
use icu_datetime::fieldsets::builder::ZoneStyle;
use icu_datetime::fieldsets::enums::{CompositeDateTimeFieldSet, CompositeFieldSet};
use icu_datetime::options::{Alignment, Length, SubsecondDigits, TimePrecision, YearStyle};
use icu_datetime::DateTimeFormatter;
use icu_locale_core::extensions::unicode::{key, Value};
use icu_locale_core::Locale;
use icu_time::zone::IanaParser;
use icu_time::{DateTime, Time, ZonedDateTime};
use writeable::Writeable;

const JULIAN_DAY_OF_RATA_DIE_0: i64 = 1_721_425;

fn calendar(name: &str) -> Option<AnyCalendar> {
    let kind = match name {
        "gregorian" => AnyCalendarKind::Gregorian,
        "buddhist" => AnyCalendarKind::Buddhist,
        "japanese" => AnyCalendarKind::Japanese,
        "roc" => AnyCalendarKind::Roc,
        "iso8601" => AnyCalendarKind::Iso,
        "persian" => AnyCalendarKind::Persian,
        "islamic-civil" => AnyCalendarKind::HijriTabularTypeIIFriday,
        "islamic-tbla" => AnyCalendarKind::HijriTabularTypeIIThursday,
        "islamic-umalqura" => AnyCalendarKind::HijriUmmAlQura,
        "hebrew" => AnyCalendarKind::Hebrew,
        "chinese" => AnyCalendarKind::Chinese,
        "dangi" => AnyCalendarKind::Dangi,
        "coptic" => AnyCalendarKind::Coptic,
        "ethiopic" => AnyCalendarKind::Ethiopian,
        "ethiopic-amete-alem" => AnyCalendarKind::EthiopianAmeteAlem,
        "indian" => AnyCalendarKind::Indian,
        _ => return None,
    };
    Some(AnyCalendar::new(kind))
}

fn arithmetic(line: &str) -> String {
    let f: Vec<&str> = line.split('\t').collect();
    let Some(cal) = calendar(f[1]) else { return "error".into() };
    let day = Date::from_rata_die(RataDie::new(f[2].parse::<i64>().unwrap() - JULIAN_DAY_OF_RATA_DIE_0), Ref(&cal));
    // "F <calendar> <julian day>": the day's extended year, month code and day (as `icu4s-verify calendar-arithmetic`).
    if f[0] == "F" {
        return format!("{}-{}-{}", day.year().extended_year(), day.month().to_input().code().0, day.day_of_month().0);
    }
    if f[0] == "A" {
        let n: Vec<i64> = f[3..7].iter().map(|x| x.parse().unwrap()).collect();
        let duration = DateDuration {
            is_negative: n.iter().any(|&x| x < 0),
            years: n[0].unsigned_abs() as u32,
            months: n[1].unsigned_abs() as u32,
            weeks: n[2].unsigned_abs() as u32,
            days: n[3].unsigned_abs() as u32,
        };
        let mut options = DateAddOptions::default();
        options.overflow = Some(Overflow::Constrain);
        match day.try_added_with_options(duration, options) {
            Ok(result) => (result.to_rata_die().to_i64_date() + JULIAN_DAY_OF_RATA_DIE_0).to_string(),
            Err(_) => "error".into(),
        }
    } else {
        let other = Date::from_rata_die(RataDie::new(f[3].parse::<i64>().unwrap() - JULIAN_DAY_OF_RATA_DIE_0), Ref(&cal));
        let mut options = DateDifferenceOptions::default();
        options.largest_unit = Some(DateDurationUnit::Years);
        match day.try_until_with_options(&other, options) {
            Ok(d) => {
                let sign: i64 = if d.is_negative { -1 } else { 1 };
                format!("{} {} {}", sign * d.years as i64, sign * d.months as i64, sign * (d.days as i64 + 7 * d.weeks as i64))
            }
            Err(_) => "error".into(),
        }
    }
}

fn mode(name: &str) -> SignedRoundingMode {
    match name {
        "Ceil" => SignedRoundingMode::Ceil,
        "Floor" => SignedRoundingMode::Floor,
        "HalfCeil" => SignedRoundingMode::HalfCeil,
        "HalfFloor" => SignedRoundingMode::HalfFloor,
        "Expand" => SignedRoundingMode::Unsigned(UnsignedRoundingMode::Expand),
        "Trunc" => SignedRoundingMode::Unsigned(UnsignedRoundingMode::Trunc),
        "HalfExpand" => SignedRoundingMode::Unsigned(UnsignedRoundingMode::HalfExpand),
        "HalfTrunc" => SignedRoundingMode::Unsigned(UnsignedRoundingMode::HalfTrunc),
        "HalfEven" => SignedRoundingMode::Unsigned(UnsignedRoundingMode::HalfEven),
        _ => panic!("rounding mode {name}"),
    }
}

fn increment(name: &str) -> RoundingIncrement {
    match name {
        "MultiplesOf1" => RoundingIncrement::MultiplesOf1,
        "MultiplesOf2" => RoundingIncrement::MultiplesOf2,
        "MultiplesOf5" => RoundingIncrement::MultiplesOf5,
        "MultiplesOf25" => RoundingIncrement::MultiplesOf25,
        _ => panic!("increment {name}"),
    }
}

fn decimal(line: &str) -> String {
    let f: Vec<&str> = line.split('\t').collect();
    let Ok(mut number) = Decimal::try_from_str(f[0]) else { return "error".into() };
    if f.len() > 1 {
        for operation in f[1].split('|').filter(|x| !x.is_empty()) {
            let p: Vec<&str> = operation.split(' ').collect();
            let position: i16 = p.get(1).and_then(|x| x.parse().ok()).unwrap_or(0);
            match p[0] {
                "ceil" => number.ceil(position),
                "floor" => number.floor(position),
                "expand" => number.expand(position),
                "trunc" => number.trunc(position),
                "round" => number.round(position),
                "round_with_mode" => number.round_with_mode(position, mode(p[2])),
                "round_with_mode_and_increment" => number.round_with_mode_and_increment(position, mode(p[2]), increment(p[3])),
                "multiply_pow10" => number.multiply_pow10(position),
                "pad_start" => number.absolute.pad_start(position),
                "pad_end" => number.absolute.pad_end(position),
                "set_max_position" => number.absolute.set_max_position(position),
                "trim_start" => number.absolute.trim_start(),
                "trim_end" => number.absolute.trim_end(),
                "trim_end_if_integer" => number.absolute.trim_end_if_integer(),
                "sign_display" => number.apply_sign_display(match p[1] {
                    "Auto" => SignDisplay::Auto,
                    "Never" => SignDisplay::Never,
                    "Always" => SignDisplay::Always,
                    "ExceptZero" => SignDisplay::ExceptZero,
                    "Negative" => SignDisplay::Negative,
                    other => panic!("sign display {other}"),
                }),
                other => panic!("operation {other}"),
            }
        }
    }
    number.to_string()
}

/// The builder of a line of Verification/fieldset-cases.txt ("ymd medium column full - -",
/// "zone - auto auto - specificLong@Europe/Berlin").
fn builder(spec: &str) -> FieldSetBuilder {
    let w: Vec<&str> = spec.split(' ').collect();
    let mut builder = FieldSetBuilder::new();
    let kind = w[0];
    let date = if kind == "t" { "" } else { kind.strip_suffix('t').unwrap_or(kind) };
    builder.date_fields = match date {
        "d" => Some(DateFields::D),
        "md" => Some(DateFields::MD),
        "ymd" => Some(DateFields::YMD),
        "de" => Some(DateFields::DE),
        "mde" => Some(DateFields::MDE),
        "ymde" => Some(DateFields::YMDE),
        "e" => Some(DateFields::E),
        "y" => Some(DateFields::Y),
        "m" => Some(DateFields::M),
        "ym" => Some(DateFields::YM),
        _ => None,
    };
    builder.length = match w[1] {
        "long" => Some(Length::Long),
        "short" => Some(Length::Short),
        "medium" => Some(Length::Medium),
        _ => None,
    };
    if w[2] == "column" {
        builder.alignment = Some(Alignment::Column);
    }
    builder.year_style = match w[3] {
        "full" => Some(YearStyle::Full),
        "withEra" => Some(YearStyle::WithEra),
        _ => None,
    };
    builder.time_precision = match w[4] {
        "hour" => Some(TimePrecision::Hour),
        "minute" => Some(TimePrecision::Minute),
        "second" => Some(TimePrecision::Second),
        "minuteOptional" => Some(TimePrecision::MinuteOptional),
        "subsecond3" => Some(TimePrecision::Subsecond(SubsecondDigits::S3)),
        _ => None,
    };
    builder.zone_style = match w[5].split('@').next().unwrap() {
        "specificLong" => Some(ZoneStyle::SpecificLong),
        "specificShort" => Some(ZoneStyle::SpecificShort),
        "genericLong" => Some(ZoneStyle::GenericLong),
        "genericShort" => Some(ZoneStyle::GenericShort),
        "localizedOffsetLong" => Some(ZoneStyle::LocalizedOffsetLong),
        "localizedOffsetShort" => Some(ZoneStyle::LocalizedOffsetShort),
        "location" => Some(ZoneStyle::Location),
        "exemplarCity" => Some(ZoneStyle::ExemplarCity),
        _ => None,
    };
    builder
}

/// The field set of a line without a zone.
fn field_set(spec: &str) -> Option<CompositeDateTimeFieldSet> {
    builder(spec).build_composite_datetime().ok()
}

/// The field set of a line with a zone.
fn zoned_field_set(spec: &str) -> Option<CompositeFieldSet> {
    builder(spec).build_composite().ok()
}

/// 2025-01-05 14:07:09.25 UTC in the zones of Verification/fieldset-cases.txt, as RFC 9557 text (their offsets in
/// January 2025).
fn zoned_instant(zone: &str) -> Option<&'static str> {
    Some(match zone {
        "Europe/Berlin" => "2025-01-05T15:07:09.25+01:00[Europe/Berlin]",
        "America/Los_Angeles" => "2025-01-05T06:07:09.25-08:00[America/Los_Angeles]",
        "America/New_York" => "2025-01-05T09:07:09.25-05:00[America/New_York]",
        "Asia/Tokyo" => "2025-01-05T23:07:09.25+09:00[Asia/Tokyo]",
        "Australia/Sydney" => "2025-01-06T01:07:09.25+11:00[Australia/Sydney]",
        _ => return None,
    })
}

fn fieldsets(sets: &[String], calendar: &str, locale_text: &str, out: &mut impl Write) {
    let ca = match calendar {
        "gregorian" => "gregory",
        "ethiopic-amete-alem" => "ethioaa",
        other => other,
    };
    let instant = DateTime { date: Date::try_new_iso(2025, 1, 5).unwrap(), time: Time::try_new(14, 7, 9, 250_000_000).unwrap() };
    for set in sets {
        let pattern = match locale_text.parse::<Locale>() {
            Err(_) => "ERROR".to_string(),
            Ok(mut locale) => {
                locale.extensions.unicode.keywords.set(key!("ca"), Value::try_from_str(ca).unwrap());
                if !set.ends_with(" -") {
                    let zone = set.rsplit('@').next().unwrap();
                    let zoned = zoned_instant(zone).and_then(|text| ZonedDateTime::try_strict_from_str(text, Iso, IanaParser::new()).ok());
                    let made = |spec: &str| {
                        let formatter = DateTimeFormatter::try_new((&locale).into(), zoned_field_set(spec)?).ok()?;
                        let formatted = formatter.format(zoned.as_ref()?);
                        Some((formatted.pattern().write_to_string().into_owned(), formatted.write_to_string().into_owned()))
                    };
                    match (made(set), made(&format!("zone - auto auto - {}", set.rsplit(' ').next().unwrap()))) {
                        (Some((pattern, text)), Some((_, alone))) => format!("{pattern}\t{text}\t{alone}"),
                        _ => "ERROR\tERROR\tERROR".to_string(),
                    }
                } else {
                match field_set(set) {
                    None => "ERROR".to_string(),
                    Some(fs) => match DateTimeFormatter::try_new((&locale).into(), fs) {
                        Ok(formatter) => formatter.format(&instant).pattern().write_to_string().into_owned(),
                        Err(_) => "ERROR".to_string(),
                    },
                }
                }
            }
        };
        writeln!(out, "{locale_text}\t{calendar}\t{set}\t{pattern}").unwrap();
    }
}

fn main() {
    let mode = std::env::args().nth(1).unwrap_or_default();
    if mode == "fieldsets" {
        let sets: Vec<String> = std::fs::read_to_string(std::env::args().nth(2).unwrap()).unwrap().lines().map(String::from).collect();
        let calendar = std::env::args().nth(3).unwrap();
        let mut out = io::BufWriter::new(io::stdout().lock());
        for line in io::stdin().lock().lines() {
            let line = line.unwrap();
            if !line.is_empty() {
                fieldsets(&sets, &calendar, &line, &mut out);
            }
        }
        return;
    }
    let stdin = io::stdin();
    let mut out = io::BufWriter::new(io::stdout().lock());
    for line in stdin.lock().lines() {
        let line = line.unwrap();
        if line.is_empty() {
            continue;
        }
        let result = match mode.as_str() {
            "arithmetic" => arithmetic(&line),
            "decimal" => decimal(&line),
            _ => panic!("mode {mode}: arithmetic, decimal"),
        };
        writeln!(out, "{line}\t{result}").unwrap();
    }
}
