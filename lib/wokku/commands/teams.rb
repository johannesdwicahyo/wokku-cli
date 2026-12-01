# frozen_string_literal: true

# --- Teams + team members ---

register "teams", "List the teams you have access to (usage: wokku teams)" do
  data = api(:get, "/teams")
  rows = data.is_a?(Array) ? data : []
  if rows.empty?
    Wokku::Output.status "no teams"
    next
  end
  rows.each do |t|
    Wokku::Output.status "#{t['id']}  #{t['name']}"
  end
end

register "teams:create", "Create a team (usage: wokku teams:create NAME)" do
  name = ARGV.shift || abort("Usage: wokku teams:create NAME")
  data = api(:post, "/teams", { name: name })
  team_id = data.is_a?(Hash) ? data["id"] : nil
  Wokku::Output.status "Team created#{team_id ? " (id=#{team_id})" : ''}."
end

register "teams:members", "List members of a team (usage: wokku teams:members TEAM_ID)" do
  team_id = ARGV.shift || abort("Usage: wokku teams:members TEAM_ID")
  data = api(:get, "/teams/#{team_id}/members")
  rows = data.is_a?(Array) ? data : []
  if rows.empty?
    Wokku::Output.status "no members"
    next
  end
  rows.each do |m|
    Wokku::Output.status "#{m['id']}  #{m['email']}  #{m['role']}"
  end
end

register "teams:members:add", "Invite a user to a team; they join once they accept. Usage: wokku teams:members:add TEAM_ID --email EMAIL [--role member|admin]" do
  team_id = ARGV.shift || abort("Usage: wokku teams:members:add TEAM_ID --email EMAIL [--role member|admin]")
  email = nil
  role  = "member"
  while arg = ARGV.shift
    case arg
    when "--email" then email = ARGV.shift
    when "--role"  then role  = ARGV.shift
    end
  end
  abort "Missing --email" if email.nil? || email.empty?

  data = api(:post, "/teams/#{team_id}/members", { email: email, role: role })
  Wokku::Output.status "Invited #{email} as #{role}. They join once they accept (wokku teams:invitations)."
  Wokku::Output.status "Invitation id=#{data['invitation_id']}, expires #{data['expires_at']}" if data.is_a?(Hash) && data["invitation_id"]
end

register "teams:invitations", "List team invitations addressed to you (usage: wokku teams:invitations)" do
  data = api(:get, "/invitations")
  rows = data.is_a?(Array) ? data : []
  if rows.empty?
    Wokku::Output.status "no pending invitations"
    next
  end
  rows.each do |i|
    Wokku::Output.status "#{i['id']}  #{i['team_name']}  #{i['role']}  from #{i['invited_by']}  expires #{i['expires_at']}"
  end
end

register "teams:invitations:accept", "Accept a team invitation (usage: wokku teams:invitations:accept INVITATION_ID)" do
  id = ARGV.shift || abort("Usage: wokku teams:invitations:accept INVITATION_ID (see `wokku teams:invitations`)")
  data = api(:post, "/invitations/#{id}/accept")
  Wokku::Output.status "Joined #{data.is_a?(Hash) ? data['team_name'] : 'the team'}."
end

register "teams:invitations:decline", "Decline a team invitation (usage: wokku teams:invitations:decline INVITATION_ID)" do
  id = ARGV.shift || abort("Usage: wokku teams:invitations:decline INVITATION_ID (see `wokku teams:invitations`)")
  api(:post, "/invitations/#{id}/decline")
  Wokku::Output.status "Invitation declined."
end

register "teams:members:remove", "Remove a member from a team (usage: wokku teams:members:remove TEAM_ID MEMBERSHIP_ID)" do
  team_id = ARGV.shift || abort("Usage: wokku teams:members:remove TEAM_ID MEMBERSHIP_ID")
  membership_id = ARGV.shift || abort("Missing MEMBERSHIP_ID. Get it from `wokku teams:members TEAM_ID`.")
  api(:delete, "/teams/#{team_id}/members/#{membership_id}")
  Wokku::Output.status "Member removed."
end

register "teams:members:role", "Change a member's role (usage: wokku teams:members:role TEAM_ID MEMBERSHIP_ID viewer|member|admin)" do
  team_id = ARGV.shift || abort("Usage: wokku teams:members:role TEAM_ID MEMBERSHIP_ID viewer|member|admin")
  membership_id = ARGV.shift || abort("Missing MEMBERSHIP_ID. Get it from `wokku teams:members TEAM_ID`.")
  role = ARGV.shift || abort("Missing role: viewer, member or admin")
  data = api(:patch, "/teams/#{team_id}/members/#{membership_id}", { role: role })
  Wokku::Output.status "#{data.is_a?(Hash) ? data['email'] : 'Member'} is now #{data.is_a?(Hash) ? data['role'] : role}."
end
