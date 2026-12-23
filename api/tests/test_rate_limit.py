import socket

import pytest
from starlette.requests import Request

from rate_limit import client_address

NGINX = "10.0.0.5"
CLIENT = "198.51.100.1"


def request_from(peer: str, forwarded: str | None = None) -> Request:
    headers = [(b"x-forwarded-for", forwarded.encode())] if forwarded else []
    return Request({"type": "http", "headers": headers, "client": (peer, 1234)})


@pytest.fixture
def nginx_running(monkeypatch):
    monkeypatch.setattr(socket, "gethostbyname", lambda _name: NGINX)


@pytest.mark.usefixtures("nginx_running")
def test_uses_the_address_nginx_forwards():
    assert client_address(request_from(NGINX, CLIENT)) == CLIENT


@pytest.mark.usefixtures("nginx_running")
def test_ignores_the_header_from_anyone_else():
    assert client_address(request_from("10.0.0.9", CLIENT)) == "10.0.0.9"


def test_ignores_the_header_when_nginx_is_not_found(monkeypatch):
    def not_found(_name):
        raise socket.gaierror

    monkeypatch.setattr(socket, "gethostbyname", not_found)
    assert client_address(request_from(NGINX, CLIENT)) == NGINX


def test_uses_the_peer_without_a_header():
    assert client_address(request_from("10.0.0.9")) == "10.0.0.9"
