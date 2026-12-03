"""Copie les scripts de l'assistant de réservation depuis PadelUp Neo (ios/App/ProviderWeb.swift, dépôt plie) vers
lib/features/booking/assistant_js.dart, pour que les deux apps fassent exactement les mêmes gestes.

Usage : python3 tool/sync_assistant_js.py <chemin vers ProviderWeb.swift>
"""
import re
import sys

src = open(sys.argv[1], encoding='utf-8').read()
D = '"' + '""'


def raw(name):
    start = src.index('static let ' + name + ' = ')
    open_ = src.index('#' + D + '\n', start) + len(D) + 2
    end = src.index(D + '#', open_)
    return src[open_:src.rindex('\n', 0, end)]


parts = {
    'commonJS': raw('commonJS'),
    'stepJS': raw('stepJS'),
    'snapshotJS': raw('snapshotJS'),
    'confirmJS': raw('confirmJS'),
    'netRecorderJS': raw('script'),
}
out = ['// Généré par tool/sync_assistant_js.py depuis PadelUp Neo (ios/App/ProviderWeb.swift) : ne pas modifier à la main.',
       '// Les gestes de l\'assistant de réservation sur les pages Playtomic et Anybuddy : il s\'arrête toujours au paiement.',
       '// ignore_for_file: prefer_single_quotes, lines_longer_than_80_chars', '']
for name, body in parts.items():
    # Swift : indentation de 4 espaces dans les chaînes multi-lignes.
    lines = [l[4:] if l.startswith('    ') else l for l in body.split('\n')]
    text = '\n'.join(lines)
    assert "'''" not in text, name
    out.append(f"const String {name} = r'''\n{text}\n''';\n")
out.append("/// L'état de la page (paiement, connexion, erreur…).")
out.append("const String stateJS = '$commonJS\\nreturn pageState();';")
out.append("/// Un tour de l'assistant (arguments : time, duration, resource, attempt, price, share).")
out.append("const String stepScript = '$commonJS\\n$stepJS';")
out.append("const String snapshotScript = '$commonJS\\n$snapshotJS';")
out.append("const String confirmScript = '$commonJS\\n$confirmJS';")
open('lib/features/booking/assistant_js.dart', 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('ok', {k: len(v) for k, v in parts.items()})
