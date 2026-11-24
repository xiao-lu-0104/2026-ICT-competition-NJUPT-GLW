# Generate an OFFLINE audio candidate only after check_audio_signoff.py passes.
# This never contacts hardware or replaces a grading image.
if {[llength $argv]!=2} {error "Usage: emit_audio_candidate.tcl <signoff.json> <new-outdir>"}
set approval [file normalize [lindex $argv 0]]
set out [file normalize [lindex $argv 1]]
if {[file exists $out]} {error "Refusing to overwrite candidate output"}
set validate {
import hashlib,json,sys
from pathlib import Path
def digest(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()
a=json.loads(Path(sys.argv[1]).read_text())
assert a['offline_bit_candidate_authorized'] and not a['board_audio_verified']
assert not a['grading_image_replaced'] and not a['scheduler_enabled']
assert digest(a['dcp'])==a['dcp_sha256']
for p,h in a['evidence_sha256'].items():
    assert digest(p)==h, 'Evidence changed: '+p
    if Path(p).name=='source_manifest.json':
        for item in json.loads(Path(p).read_text())['inputs']:
            assert digest(item['path'])==item['sha256'], 'Build input changed: '+item['path']
print(a['dcp'])
}
set dcp [exec python -c $validate $approval]
file mkdir $out
set_param general.maxThreads 4
open_checkpoint $dcp
# Check the saved implementation itself immediately before generation.
if {[get_property SLACK [get_timing_paths -delay_type max -max_paths 1]]<0 ||
    [get_property SLACK [get_timing_paths -delay_type min -max_paths 1]]<0} {error "Saved candidate fails timing"}
report_drc -file $out/drc.rpt
if {[llength [get_drc_violations -filter {SEVERITY == Error}]]} {error "Candidate DRC errors"}
write_bitstream $out/soc_board_audio.bit
set record {
import hashlib,json,sys
from pathlib import Path
p=Path(sys.argv[1]); bit=p/'soc_board_audio.bit'; a=Path(sys.argv[2])
r={'offline_audio_candidate':True,'board_audio_verified':False,'grading_image_replaced':False,
   'bit_file':str(bit),'bit_sha256':hashlib.sha256(bit.read_bytes()).hexdigest(),
   'signoff_file':str(a),'signoff_sha256':hashlib.sha256(a.read_bytes()).hexdigest()}
(p/'candidate_manifest.json').write_text(json.dumps(r,indent=2)+'\n')
print('OFFLINE AUDIO BIT GENERATED; no hardware contacted: '+r['bit_sha256'])
}
puts [exec python -c $record $out $approval]
exit
