"""Rebuild the checker from only verifier sources. Requires moon in PATH.
No parent workspace, analyzer, producer or npm dependencies in the build directory.
"""
import hashlib, pathlib, shutil, subprocess, tempfile
HERE=pathlib.Path(__file__).resolve().parent
with tempfile.TemporaryDirectory(prefix='teachset-verifier-build-') as td:
    project=pathlib.Path(td)/'verify';shutil.copytree(HERE.parent/'verify',project,ignore=shutil.ignore_patterns('_build','target','.mooncakes','.git'))
    subprocess.run(['moon','build','--release','--target','js','cmd/check'],cwd=project,check=True)
    candidates=list((project/'_build'/'js'/'release'/'build').rglob('check.js'));assert len(candidates)==1,candidates
    # Test a fresh binary before installing it as the handoff executable.
    subprocess.run(['python3',HERE/'accept.py',candidates[0]],check=True)
    target=HERE/'check.cjs';shutil.copyfile(candidates[0],target);print('sha256:',hashlib.sha256(target.read_bytes()).hexdigest(),' ',target.name)
