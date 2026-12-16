# This guard compares required contexts to job IDs; custom job names and matrix contexts need explicit mapping.
export def missing-check-contexts [ruleset: string, required: list<string>, job_ids: list<string>] {
  $required
  | where {|context| not ($job_ids | any {|job| $job == $context }) }
  | each {|context| $"ruleset '($ruleset)' requires status check '($context)', but no workflow job with that id exists" }
}

export def workflow-files [directory: path] {
  let yml = (glob ($directory | path join '*.yml'))
  let yaml = (glob ($directory | path join '*.yaml'))
  ($yml | append $yaml | uniq)
}

def fail-command [result: record, operation: string] {
  if $result.exit_code != 0 {
    print --stderr $"($operation) failed: ($result.stderr | str trim)"
    exit $result.exit_code
  }
  $result.stdout
}

def main [repo?: string] {
  let repo_name = if $repo == null {
    let result = (do { ^gh repo view --json nameWithOwner --jq .nameWithOwner } | complete)
    (fail-command $result 'gh repo view' | str trim)
  } else {
    $repo
  }

  let workflow_files = (workflow-files '.github/workflows')
  let job_ids = (
    $workflow_files
    | each {|file|
      let result = (do { ^nix run nixpkgs#yq-go -- -r '.jobs | keys[]' $file } | complete)
      (fail-command $result $"yq ($file)" | lines)
    }
    | flatten
    | uniq
  )

  let rulesets = (do { ^gh api $"repos/($repo_name)/rulesets" --paginate --jq '.[].id' } | complete)
  let ruleset_ids = (fail-command $rulesets 'gh api rulesets' | lines)
  mut errors = []

  for ruleset_id in $ruleset_ids {
    let name_result = (do { ^gh api $"repos/($repo_name)/rulesets/($ruleset_id)" --jq '.name' } | complete)
    let name = (fail-command $name_result $"gh api ruleset ($ruleset_id)" | str trim)
    let required_result = (do { ^gh api $"repos/($repo_name)/rulesets/($ruleset_id)" --jq '.rules[] | select(.type=="required_status_checks") | .parameters.required_status_checks[].context' } | complete)
    let required = (fail-command $required_result $"gh api required checks for ($ruleset_id)" | lines)
    $errors = ($errors | append (missing-check-contexts $name $required $job_ids))
  }

  if ($errors | is-not-empty) {
    $errors | each {|message| print --stderr $"ERROR: ($message)" }
    exit 1
  }

  print 'OK: required status checks across all rulesets match an existing workflow job id.'
}
