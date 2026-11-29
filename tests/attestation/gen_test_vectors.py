#!/usr/bin/env python3
# AttestParse のテスト用に、合成した Key Attestation 拡張（DER）を生成する。
# 実在の証明書ではなく、スキーマどおりに手組みした検証用バイト列。
import struct
import sys


def length(n):
    if n < 0x80:
        return bytes([n])
    b = n.to_bytes((n.bit_length() + 7) // 8, "big")
    return bytes([0x80 | len(b)]) + b


def tlv(tag_bytes, content):
    return tag_bytes + length(len(content)) + content


def integer(n):
    b = n.to_bytes(max(1, (n.bit_length() + 7) // 8), "big")
    if b[0] & 0x80:
        b = b"\x00" + b
    return tlv(b"\x02", b)


def enumerated(n):
    return tlv(b"\x0a", bytes([n]))


def octet(data):
    return tlv(b"\x04", data)


def boolean(v):
    return tlv(b"\x01", b"\xff" if v else b"\x00")


def sequence(content):
    return tlv(b"\x30", content)


def ctx(tag, content):
    # context-specific, constructed
    if tag <= 30:
        return tlv(bytes([0xA0 | tag]), content)
    # 高タグ番号形式: 基数128
    digits = []
    n = tag
    while True:
        digits.append(n & 0x7F)
        n >>= 7
        if n == 0:
            break
    digits.reverse()
    enc = bytes([(d | 0x80) for d in digits[:-1]] + [digits[-1]])
    return tlv(b"\xbf" + enc, content)


def root_of_trust(key, locked, state, boot_hash=None):
    body = octet(key) + boolean(locked) + enumerated(state)
    if boot_hash is not None:
        body += octet(boot_hash)
    # AOSP スキーマ: rootOfTrust は [704] EXPLICIT
    return ctx(704, sequence(body))


def attestation_application_id():
    # [709] は attestationApplicationId（OCTET STRING で包まれた SEQUENCE）。
    # RootOfTrust と取り違えやすい実在タグなので、テストに含めて
    # 「読み飛ばされる」ことを保証する。
    inner = sequence(tlv(b"\x31", octet(b"com.dgtlchika.rootdiag")) + tlv(b"\x31", octet(b"\x01" * 32)))
    return ctx(709, octet(inner))


def key_description(version, sec_level, km_version, km_sec, sw, tee):
    body = (
        integer(version)
        + enumerated(sec_level)
        + integer(km_version)
        + enumerated(km_sec)
        + octet(b"\xaa" * 16)  # challenge
        + octet(b"")           # uniqueId
        + sequence(sw)
        + sequence(tee)
    )
    # getExtensionValue() 形式: OCTET STRING で包む
    return octet(sequence(body))


# ケース1: TEE attestation、RootOfTrust は teeEnforced 側、Verified / locked
sw1 = ctx(1, tlv(b"\x31", integer(1)))  # purpose = {SIGN}
tee1 = (
    ctx(702, integer(0))            # origin
    + ctx(705, integer(150000))     # osVersion
    + attestation_application_id()  # [709] は RootOfTrust ではない
    + root_of_trust(b"\x11" * 32, True, 0, b"\x22" * 32)
)
case1 = key_description(100, 1, 100, 1, sw1, tee1)

# ケース2: Software attestation、RootOfTrust は softwareEnforced 側、Unlocked / unlocked、hash なし
sw2 = root_of_trust(b"\x00" * 32, False, 2)
case2 = key_description(4, 0, 4, 0, sw2, b"")

with open(sys.argv[1], "wb") as f:
    f.write(case1)
with open(sys.argv[2], "wb") as f:
    f.write(case2)
print("generated", len(case1), len(case2))
