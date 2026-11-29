"""Tiny independent example producer, not a production solver. Python stdlib only.
Run against the bundled fixtures. Refuses large inputs. It never imports MoonBit,
consults the verifier, or puts a claimed minimum in its output. Pipe stdout to file.
"""
from itertools import combinations
import json
import sys


def issue(task):
    names = task['rules']; table = dict(zip(names, task['labels']))
    tid = task['target']; allowed = task['allowed']; qids = task['questions']
    if len(allowed) > 12 or len(names) > 64:
        raise ValueError('toy producer accepts at most 12 allowed questions and 64 rules')
    col = {name: qids.index(name) for name in allowed}
    wrong = [name for name in names if name != tid]
    def survivor(qs):
        return next((r for r in wrong if all(table[r][col[q]] == table[tid][col[q]] for q in qs)), None)
    fmt = {'format':'teach-cert/1'}
    r = survivor(allowed)
    if r is not None:
        return dict(fmt,kind='indistinguishable',rival=r)
    for k in range(len(allowed)+1):
        for lesson in combinations(allowed,k):
            if survivor(lesson) is not None: continue
            lower = [{'questions':list(qs),'rival':survivor(qs)} for qs in combinations(allowed,k-1)] if k else []
            return dict(fmt,kind='minimum',lesson=[[q,table[tid][col[q]]] for q in lesson],lower=lower)
    raise AssertionError('valid finite tasks always have one of the two certificate types')

if __name__ == '__main__':
    with open(sys.argv[1],encoding='utf-8') as f: print(json.dumps(issue(json.load(f)), ensure_ascii=False, indent=2))
