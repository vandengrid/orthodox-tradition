"""Universal prayer / section UUIDs for the bundled database.

Prayers and sections are keyed by a deterministic **UUIDv5** so the id is stable
and reproducible across rebuilds and shared across languages. The Russian (Civil)
table is the etalon: a prayer's uid is derived from its etalon integer id, and
every other language reuses that same uid for the same prayer (Church Slavonic and
English map onto it). The in-content `id_prayer=` / `id_akafist=` links embed the
uid, so the uid is the app-wide identity of a prayer.

THESE UIDS ARE PERMANENT. On a future data refresh (see "How to refresh / add a
year" in CLAUDE.md), PRESERVE the uids already in the shipped DB — match new rows
to the existing ones and keep their uid; only mint a uid for a genuinely *new*
prayer, with `prayer_uid()` below so it is stable too. Regenerating existing uids
from scratch with a different key (or a different namespace) would break all ~1150
in-content links and the whole cross-language mapping.

The etalon integer id that seeded an existing prayer's uid is preserved in that
row's `sort` column (it was the prayer's old integer `_id`), so
`prayer_uid('pr', row['sort'])` reproduces an existing uid exactly.
"""
import uuid

# Fixed project namespace. DO NOT CHANGE — every prayer and section uid depends on
# it. Its literal value (record it if you ever move off Python):
#   uuid5(NAMESPACE_DNS, "prayers.orthodoxway.vandengrid")
#   = 1f4afd03-669d-505c-a97f-643e750ffca1
NAMESPACE = uuid.uuid5(uuid.NAMESPACE_DNS, "prayers.orthodoxway.vandengrid")


def prayer_uid(kind: str, etalon_id: int) -> str:
    """UUID for a prayer. [kind] is 'pr' or 'ak'; [etalon_id] is the Russian
    etalon prayer id (its `sort` value in the shipped DB)."""
    return str(uuid.uuid5(NAMESPACE, f"prayer:{kind}:{etalon_id}"))


def new_prayer_uid(kind: str, key: str) -> str:
    """UUID for a genuinely new prayer that has no Russian etalon (so no etalon
    id to seed it): seeded by a stable, descriptive [key] instead, e.g.
    new_prayer_uid('pr', 'jv:three-canons-sweetest-jesus') for the Jordanville
    set's three canons. The key is permanent once shipped, like any uid."""
    return str(uuid.uuid5(NAMESPACE, f"prayer:{kind}:{key}"))


def section_uid(kind: str, etalon_group_id: int) -> str:
    """UUID for a section, from the Russian etalon group id."""
    return str(uuid.uuid5(NAMESPACE, f"section:{kind}:{etalon_group_id}"))


if __name__ == "__main__":
    # Self-check: these are the uids in the shipped DB (db v107). If either line
    # fails, the scheme has drifted and a rebuild would break every prayer link.
    print("NAMESPACE =", NAMESPACE)
    assert prayer_uid("pr", 164) == "270de96d-e362-5038-a6a0-ec2719f1f76f", \
        prayer_uid("pr", 164)      # the Creed (Символ веры)
    assert prayer_uid("pr", 17) == "a6905ef9-8312-52da-902d-b687bd9137f8", \
        prayer_uid("pr", 17)       # Psalm 50
    print("OK: reproduces the shipped Creed and Psalm 50 uids.")
