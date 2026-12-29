"""How the API keeps Google's token certificates: cached as told, refreshed with care."""

import datetime
from collections.abc import Callable

import httpx
import pytest
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec, rsa
from cryptography.x509.oid import NameOID

from app.auth import GOOGLE_CERTIFICATES_URL, GoogleCertificates


def certificate_pem(private_key: rsa.RSAPrivateKey | ec.EllipticCurvePrivateKey) -> str:
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "test")])
    now = datetime.datetime.now(datetime.UTC)
    certificate = (
        x509.CertificateBuilder()
        .subject_name(name)
        .issuer_name(name)
        .public_key(private_key.public_key())
        .serial_number(x509.random_serial_number())
        .not_valid_before(now - datetime.timedelta(days=1))
        .not_valid_after(now + datetime.timedelta(days=1))
        .sign(private_key, hashes.SHA256())
    )
    return certificate.public_bytes(serialization.Encoding.PEM).decode()


RSA_KEY = rsa.generate_private_key(public_exponent=65537, key_size=2048)
OTHER_RSA_KEY = rsa.generate_private_key(public_exponent=65537, key_size=2048)


class FakeGoogle:
    """Answers like Google's certificate endpoint and counts the calls."""

    def __init__(self, certificates: dict[str, str], cache_control: str | None = "max-age=3600"):
        self.certificates = certificates
        self.cache_control = cache_control
        self.status = 200
        self.calls = 0

    def handler(self, request: httpx.Request) -> httpx.Response:
        assert str(request.url) == GOOGLE_CERTIFICATES_URL
        self.calls += 1
        headers = {"cache-control": self.cache_control} if self.cache_control else {}
        if self.status != 200:
            return httpx.Response(self.status, text="error")
        return httpx.Response(200, json=self.certificates, headers=headers)


class Clock:
    def __init__(self) -> None:
        self.now = 1000.0

    def __call__(self) -> float:
        return self.now


@pytest.fixture
def clock() -> Clock:
    return Clock()


def make_source(google: FakeGoogle, clock: Callable[[], float]) -> GoogleCertificates:
    http = httpx.Client(transport=httpx.MockTransport(google.handler))
    return GoogleCertificates(http=http, clock=clock)


def test_finds_a_key_and_keeps_it_for_max_age(clock: Clock) -> None:
    google = FakeGoogle({"k1": certificate_pem(RSA_KEY)})
    source = make_source(google, clock)

    key = source.key_for("k1")
    assert key is not None
    assert key.public_numbers() == RSA_KEY.public_key().public_numbers()

    clock.now += 3599
    source.key_for("k1")
    assert google.calls == 1  # still within max-age: no new fetch

    clock.now += 2
    source.key_for("k1")
    assert google.calls == 2  # max-age passed: fetched again


def test_an_unknown_key_id_refreshes_at_most_once_a_minute(clock: Clock) -> None:
    google = FakeGoogle({"k1": certificate_pem(RSA_KEY)})
    source = make_source(google, clock)
    source.key_for("k1")

    for _ in range(50):  # a flood of tokens naming a made-up key, just after a fetch
        assert source.key_for("forged") is None
    assert google.calls == 1  # no extra fetches at all

    clock.now += 61
    for _ in range(50):  # a minute later: one early refresh, not fifty
        assert source.key_for("forged") is None
    assert google.calls == 2

    clock.now += 61
    google.certificates["k2"] = certificate_pem(OTHER_RSA_KEY)  # Google rotated its keys
    assert source.key_for("k2") is not None  # found well before max-age ran out
    assert google.calls == 3


def test_a_failed_fetch_keeps_the_keys_already_known(clock: Clock) -> None:
    google = FakeGoogle({"k1": certificate_pem(RSA_KEY)}, cache_control="max-age=60")
    source = make_source(google, clock)
    assert source.key_for("k1") is not None

    google.status = 500
    clock.now += 61
    assert source.key_for("k1") is not None  # Google is down: carry on with what we had


def test_nothing_is_trusted_when_the_first_fetch_fails(clock: Clock) -> None:
    google = FakeGoogle({"k1": certificate_pem(RSA_KEY)})
    google.status = 503
    assert make_source(google, clock).key_for("k1") is None


def test_only_rsa_certificates_are_kept(clock: Clock) -> None:
    ec_key = ec.generate_private_key(ec.SECP256R1())
    google = FakeGoogle(
        {
            "rsa": certificate_pem(RSA_KEY),
            "ec": certificate_pem(ec_key),
            "junk": "not a certificate",
        }
    )
    source = make_source(google, clock)
    assert source.key_for("rsa") is not None
    assert source.key_for("ec") is None
    assert source.key_for("junk") is None


@pytest.mark.parametrize(
    ("cache_control", "expected_seconds"),
    [
        (None, 300),  # no header: a safe default
        ("public, max-age=19000, must-revalidate", 19000),
        ("max-age=5", 60),  # never more often than once a minute
        ("max-age=9999999", 24 * 3600),  # never longer than a day
    ],
)
def test_cache_time_follows_google_within_limits(
    clock: Clock, cache_control: str | None, expected_seconds: int
) -> None:
    google = FakeGoogle({"k1": certificate_pem(RSA_KEY)}, cache_control=cache_control)
    source = make_source(google, clock)
    source.key_for("k1")

    clock.now += expected_seconds - 1
    source.key_for("k1")
    assert google.calls == 1
    clock.now += 2
    source.key_for("k1")
    assert google.calls == 2
