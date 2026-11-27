-- Run AFTER importing the fixture twice as shared (revisions 1 and 2) and
-- once as private (revision 3). Run as owner/superuser in a disposable DB.
-- This script uses the fixed fixture workflow and revision IDs from README.
begin;
-- set local role atlas_shared_reader;
do $$ begin
  if (select count(*) from atlas_catalog.shared_revisions
      where workflow_id='11111111-1111-4111-8111-111111111111') <> 2 then
    raise exception 'Expected exactly two shared revisions'; end if;
  if exists(select 1 from atlas_catalog.shared_revisions
      where revision_id='44444444-4444-4444-8444-444444444444') then
    raise exception 'Private revision exposed'; end if;
  begin
    perform uid from atlas_catalog.revisiontb limit 1;
    raise exception 'Base table unexpectedly readable';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
do $$ begin
  begin
    update atlas_catalog.revisiontb set revision_no=999
      where public_id='22222222-2222-4222-8222-222222222222';
    raise exception 'Update unexpectedly succeeded';
  exception when raise_exception then
    if sqlerrm <> 'Atlas revision is immutable' then raise; end if;
  end;
end $$;
rollback;
