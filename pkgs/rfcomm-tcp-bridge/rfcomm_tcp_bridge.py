#!/usr/bin/env python3
"""Expose a Bluetooth serial (RFCOMM) printer as a local TCP socket."""

import argparse
import errno
import select
import socket
import struct
import sys

CONNECT_TIMEOUT = 10
LINGER_SECONDS = 5
CHUNK_SIZE = 4096


def log(message):
    print(message, file=sys.stderr, flush=True)


def explain(error, address):
    """Say what a failed connection most likely means."""
    if error.errno == errno.EACCES:
        # the stack reports a rejected pairing as a permission error, which
        # looks like a sandbox problem but isn't one
        return (
            "the printer refused the pairing, which usually means bluez kept an "
            f"old one that the printer has forgotten. try: bluetoothctl remove {address}"
        )
    if error.errno in (errno.EHOSTDOWN, errno.EHOSTUNREACH, errno.ETIMEDOUT):
        return "is the printer switched on and in range?"
    return None


def connect_printer(address, channel):
    """Open an RFCOMM connection to the printer at the given address."""
    printer = socket.socket(
        socket.AF_BLUETOOTH, socket.SOCK_STREAM, socket.BTPROTO_RFCOMM
    )
    try:
        # closing waits for queued data to reach the printer, instead of
        # dropping the tail of a label that was only just written
        printer.setsockopt(
            socket.SOL_SOCKET, socket.SO_LINGER, struct.pack("ii", 1, LINGER_SECONDS)
        )
        printer.settimeout(CONNECT_TIMEOUT)
        printer.connect((address, channel))
        printer.settimeout(None)
    except OSError:
        printer.close()
        raise
    return printer


def relay(client, printer):
    """Copy bytes both ways until the client or the printer hangs up."""
    peers = {client: printer, printer: client}
    while True:
        readable, _, _ = select.select(list(peers), [], [])
        for source in readable:
            data = source.recv(CHUNK_SIZE)
            if not data:
                return
            peers[source].sendall(data)


def serve(listener, address, channel, connect=connect_printer):
    """Handle clients one at a time, since a printer only takes one link."""
    while True:
        client, peer = listener.accept()
        with client:
            try:
                printer = connect(address, channel)
            except OSError as error:
                log(f"couldn't reach {address} on channel {channel}: {error}")
                hint = explain(error, address)
                if hint:
                    log(hint)
                continue
            log(f"relaying {peer[0]}:{peer[1]} to {address}")
            try:
                with printer:
                    relay(client, printer)
            except OSError as error:
                log(f"relay to {address} ended early: {error}")


def parse_args(argv):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("address", help="bluetooth address of the printer")
    parser.add_argument(
        "--channel", type=int, default=1, help="rfcomm channel (default: 1)"
    )
    parser.add_argument(
        "--listen", default="127.0.0.1", help="address to listen on (default: 127.0.0.1)"
    )
    parser.add_argument(
        "--port", type=int, default=9100, help="tcp port to listen on (default: 9100)"
    )
    return parser.parse_args(argv)


def main(argv=None):
    args = parse_args(argv)
    with socket.create_server((args.listen, args.port)) as listener:
        log(f"listening on {args.listen}:{args.port} for {args.address}")
        serve(listener, args.address, args.channel)


if __name__ == "__main__":
    main()
