-- ================================================================
-- vibeX Database Schema v2
-- Complete schema for production deployment
-- ================================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ================================================================
-- 1. PROFILES TABLE (extends Supabase auth.users)
-- ================================================================
CREATE TABLE IF NOT EXISTS profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  username TEXT UNIQUE NOT NULL,
  full_name TEXT,
  bio TEXT,
  branch TEXT,
  year INTEGER CHECK (year >= 1 AND year <= 5),
  expertise TEXT[] DEFAULT '{}',
  interests TEXT[] DEFAULT '{}',
  cookie_score INTEGER DEFAULT 0,
  privacy TEXT CHECK (privacy IN ('public', 'friends', 'private')) DEFAULT 'public',
  gender TEXT CHECK (gender IN ('male', 'female', 'other')),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ================================================================
-- 2. SESSIONS TABLE (replaces old events table)
-- ================================================================
CREATE TABLE IF NOT EXISTS sessions (
  id BIGSERIAL PRIMARY KEY,
  creator_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  session_type TEXT CHECK (session_type IN ('vibe', 'help', 'cookie', 'query')) NOT NULL,
  title TEXT NOT NULL CHECK (LENGTH(title) <= 100),
  description TEXT CHECK (LENGTH(description) <= 500),
  emoji TEXT NOT NULL,
  lat DOUBLE PRECISION NOT NULL,
  lng DOUBLE PRECISION NOT NULL,
  
  -- Timing
  event_time TIMESTAMP WITH TIME ZONE NOT NULL,
  duration INTEGER NOT NULL CHECK (duration > 0), -- minutes
  status TEXT CHECK (status IN ('scheduled', 'active', 'closed')) DEFAULT 'scheduled',
  
  -- Privacy & Filters
  privacy TEXT CHECK (privacy IN ('public', 'private')) DEFAULT 'public',
  visible_to_tags UUID[] DEFAULT '{}',
  gender_filter TEXT CHECK (gender_filter IN ('all', 'same_only')) DEFAULT 'all',
  
  -- Type-specific fields
  flow TEXT CHECK (flow IN ('seeking', 'offering')),
  help_category TEXT,
  skill_tag TEXT,
  return_time TIMESTAMP WITH TIME ZONE,
  
  -- Ownership
  current_owner_id UUID REFERENCES auth.users(id),
  
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ================================================================
-- 3. SESSION_PARTICIPANTS (many-to-many)
-- ================================================================
CREATE TABLE IF NOT EXISTS session_participants (
  id BIGSERIAL PRIMARY KEY,
  session_id BIGINT REFERENCES sessions(id) ON DELETE CASCADE NOT NULL,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  role TEXT CHECK (role IN ('creator', 'participant', 'seeking', 'offering')) DEFAULT 'participant',
  joined_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(session_id, user_id)
);

-- ================================================================
-- 4. SESSION_MESSAGES
-- ================================================================
CREATE TABLE IF NOT EXISTS session_messages (
  id BIGSERIAL PRIMARY KEY,
  session_id BIGINT REFERENCES sessions(id) ON DELETE CASCADE NOT NULL,
  sender_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  text TEXT NOT NULL CHECK (LENGTH(text) <= 100),
  is_premade BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ================================================================
-- 5. FRIENDSHIPS (bidirectional)
-- ================================================================
CREATE TABLE IF NOT EXISTS friendships (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id_1 UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  user_id_2 UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(user_id_1, user_id_2),
  CHECK (user_id_1 < user_id_2) -- Prevent duplicates
);

-- ================================================================
-- 6. FRIEND_REQUESTS
-- ================================================================
CREATE TABLE IF NOT EXISTS friend_requests (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  from_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  to_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  status TEXT CHECK (status IN ('pending', 'accepted', 'rejected')) DEFAULT 'pending',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(from_user_id, to_user_id)
);

-- ================================================================
-- 7. TAGS (custom friend organization)
-- ================================================================
CREATE TABLE IF NOT EXISTS tags (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  creator_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  name TEXT NOT NULL CHECK (LENGTH(name) <= 50),
  color TEXT NOT NULL,
  emoji TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ================================================================
-- 8. TAG_MEMBERS (many-to-many)
-- ================================================================
CREATE TABLE IF NOT EXISTS tag_members (
  id BIGSERIAL PRIMARY KEY,
  tag_id UUID REFERENCES tags(id) ON DELETE CASCADE NOT NULL,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  added_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(tag_id, user_id)
);

-- ================================================================
-- 9. VOUCHES (Cookie Score system)
-- ================================================================
CREATE TABLE IF NOT EXISTS vouches (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  session_id BIGINT REFERENCES sessions(id) ON DELETE SET NULL,
  voucher_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  receiver_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  skill TEXT NOT NULL,
  points INTEGER NOT NULL CHECK (points >= 0),
  vouch_number INTEGER NOT NULL CHECK (vouch_number >= 1),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(session_id, voucher_id, receiver_id)
);

-- ================================================================
-- 10. NOTIFICATIONS
-- ================================================================
CREATE TABLE IF NOT EXISTS notifications (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  type TEXT NOT NULL,
  actor_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  session_id BIGINT REFERENCES sessions(id) ON DELETE CASCADE,
  tag_id UUID REFERENCES tags(id) ON DELETE CASCADE,
  message TEXT,
  is_read BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ================================================================
-- 11. CONVERSATIONS (DM threads)
-- ================================================================
CREATE TABLE IF NOT EXISTS conversations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  participant_1_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  participant_2_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  last_message_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(participant_1_id, participant_2_id),
  CHECK (participant_1_id < participant_2_id)
);

-- ================================================================
-- 12. DIRECT_MESSAGES
-- ================================================================
CREATE TABLE IF NOT EXISTS direct_messages (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  conversation_id UUID REFERENCES conversations(id) ON DELETE CASCADE NOT NULL,
  sender_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  text TEXT NOT NULL CHECK (LENGTH(text) <= 100),
  is_premade BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ================================================================
-- 13. RECENT_EMOJIS (per user)
-- ================================================================
CREATE TABLE IF NOT EXISTS recent_emojis (
  id BIGSERIAL PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  emoji TEXT NOT NULL,
  last_used TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  use_count INTEGER DEFAULT 1,
  UNIQUE(user_id, emoji)
);

-- ================================================================
-- INDEXES FOR PERFORMANCE
-- ================================================================

-- Sessions
CREATE INDEX IF NOT EXISTS idx_sessions_status ON sessions(status);
CREATE INDEX IF NOT EXISTS idx_sessions_creator ON sessions(creator_id);
CREATE INDEX IF NOT EXISTS idx_sessions_type ON sessions(session_type);
CREATE INDEX IF NOT EXISTS idx_sessions_time ON sessions(event_time);
CREATE INDEX IF NOT EXISTS idx_sessions_location ON sessions(lat, lng);
CREATE INDEX IF NOT EXISTS idx_sessions_active ON sessions(status) WHERE status = 'active';

-- Participants
CREATE INDEX IF NOT EXISTS idx_participants_session ON session_participants(session_id);
CREATE INDEX IF NOT EXISTS idx_participants_user ON session_participants(user_id);

-- Friendships
CREATE INDEX IF NOT EXISTS idx_friendships_user1 ON friendships(user_id_1);
CREATE INDEX IF NOT EXISTS idx_friendships_user2 ON friendships(user_id_2);

-- Friend Requests
CREATE INDEX IF NOT EXISTS idx_friend_requests_to ON friend_requests(to_user_id) WHERE status = 'pending';
CREATE INDEX IF NOT EXISTS idx_friend_requests_from ON friend_requests(from_user_id);

-- Tags
CREATE INDEX IF NOT EXISTS idx_tags_creator ON tags(creator_id);
CREATE INDEX IF NOT EXISTS idx_tag_members_tag ON tag_members(tag_id);
CREATE INDEX IF NOT EXISTS idx_tag_members_user ON tag_members(user_id);

-- Notifications
CREATE INDEX IF NOT EXISTS idx_notifications_user ON notifications(user_id, is_read);
CREATE INDEX IF NOT EXISTS idx_notifications_unread ON notifications(user_id) WHERE is_read = FALSE;

-- Messages
CREATE INDEX IF NOT EXISTS idx_session_messages_session ON session_messages(session_id);
CREATE INDEX IF NOT EXISTS idx_direct_messages_conversation ON direct_messages(conversation_id);

-- Vouches
CREATE INDEX IF NOT EXISTS idx_vouches_receiver ON vouches(receiver_id);
CREATE INDEX IF NOT EXISTS idx_vouches_voucher ON vouches(voucher_id, receiver_id);

-- ================================================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- ================================================================

-- Enable RLS on all tables
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE session_participants ENABLE ROW LEVEL SECURITY;
ALTER TABLE session_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE friendships ENABLE ROW LEVEL SECURITY;
ALTER TABLE friend_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE tags ENABLE ROW LEVEL SECURITY;
ALTER TABLE tag_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE vouches ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE direct_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE recent_emojis ENABLE ROW LEVEL SECURITY;

-- ================================================================
-- PROFILES POLICIES
-- ================================================================

-- Users can read their own profile
CREATE POLICY "Users can read own profile" ON profiles
  FOR SELECT USING (auth.uid() = id);

-- Users can update their own profile
CREATE POLICY "Users can update own profile" ON profiles
  FOR UPDATE USING (auth.uid() = id);

-- Users can insert their own profile
CREATE POLICY "Users can insert own profile" ON profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

-- Users can read public profiles
CREATE POLICY "Users can read public profiles" ON profiles
  FOR SELECT USING (privacy = 'public');

-- Users can read friends' profiles (if privacy = 'friends')
CREATE POLICY "Users can read friends profiles" ON profiles
  FOR SELECT USING (
    privacy = 'friends' AND (
      EXISTS (
        SELECT 1 FROM friendships
        WHERE (user_id_1 = auth.uid() AND user_id_2 = profiles.id)
           OR (user_id_2 = auth.uid() AND user_id_1 = profiles.id)
      )
    )
  );

-- ================================================================
-- SESSIONS POLICIES
-- ================================================================

-- Anyone can read public sessions
CREATE POLICY "Anyone can read public sessions" ON sessions
  FOR SELECT USING (privacy = 'public');

-- Users can read private sessions if they're in the visible tags
CREATE POLICY "Users can read tagged private sessions" ON sessions
  FOR SELECT USING (
    privacy = 'private' AND (
      creator_id = auth.uid() OR
      EXISTS (
        SELECT 1 FROM tag_members tm
        WHERE tm.user_id = auth.uid()
          AND tm.tag_id = ANY(sessions.visible_to_tags)
      )
    )
  );

-- Users can create sessions
CREATE POLICY "Users can create sessions" ON sessions
  FOR INSERT WITH CHECK (auth.uid() = creator_id);

-- Users can update their own sessions
CREATE POLICY "Users can update own sessions" ON sessions
  FOR UPDATE USING (auth.uid() = creator_id OR auth.uid() = current_owner_id);

-- Users can delete their own sessions
CREATE POLICY "Users can delete own sessions" ON sessions
  FOR DELETE USING (auth.uid() = creator_id);

-- ================================================================
-- SESSION_PARTICIPANTS POLICIES
-- ================================================================

-- Users can read participants of sessions they can see
CREATE POLICY "Users can read session participants" ON session_participants
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM sessions
      WHERE sessions.id = session_participants.session_id
        AND (
          sessions.privacy = 'public' OR
          sessions.creator_id = auth.uid() OR
          EXISTS (
            SELECT 1 FROM tag_members tm
            WHERE tm.user_id = auth.uid()
              AND tm.tag_id = ANY(sessions.visible_to_tags)
          )
        )
    )
  );

-- Users can join sessions
CREATE POLICY "Users can join sessions" ON session_participants
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Users can leave sessions
CREATE POLICY "Users can leave sessions" ON session_participants
  FOR DELETE USING (auth.uid() = user_id);

-- ================================================================
-- SESSION_MESSAGES POLICIES
-- ================================================================

-- Users can read messages in sessions they're part of
CREATE POLICY "Users can read session messages" ON session_messages
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM session_participants
      WHERE session_participants.session_id = session_messages.session_id
        AND session_participants.user_id = auth.uid()
    )
  );

-- Users can send messages in sessions they're part of
CREATE POLICY "Users can send session messages" ON session_messages
  FOR INSERT WITH CHECK (
    auth.uid() = sender_id AND
    EXISTS (
      SELECT 1 FROM session_participants
      WHERE session_participants.session_id = session_messages.session_id
        AND session_participants.user_id = auth.uid()
    )
  );

-- ================================================================
-- FRIENDSHIPS POLICIES
-- ================================================================

-- Users can read their own friendships
CREATE POLICY "Users can read own friendships" ON friendships
  FOR SELECT USING (user_id_1 = auth.uid() OR user_id_2 = auth.uid());

-- Users can create friendships (handled by friend request acceptance)
CREATE POLICY "Users can create friendships" ON friendships
  FOR INSERT WITH CHECK (user_id_1 = auth.uid() OR user_id_2 = auth.uid());

-- Users can delete their own friendships
CREATE POLICY "Users can delete own friendships" ON friendships
  FOR DELETE USING (user_id_1 = auth.uid() OR user_id_2 = auth.uid());

-- ================================================================
-- FRIEND_REQUESTS POLICIES
-- ================================================================

-- Users can read requests they sent or received
CREATE POLICY "Users can read own friend requests" ON friend_requests
  FOR SELECT USING (from_user_id = auth.uid() OR to_user_id = auth.uid());

-- Users can send friend requests
CREATE POLICY "Users can send friend requests" ON friend_requests
  FOR INSERT WITH CHECK (auth.uid() = from_user_id);

-- Users can update requests they received
CREATE POLICY "Users can update received requests" ON friend_requests
  FOR UPDATE USING (auth.uid() = to_user_id);

-- Users can delete requests they sent
CREATE POLICY "Users can delete sent requests" ON friend_requests
  FOR DELETE USING (auth.uid() = from_user_id);

-- ================================================================
-- TAGS POLICIES
-- ================================================================

-- Users can read their own tags
CREATE POLICY "Users can read own tags" ON tags
  FOR SELECT USING (auth.uid() = creator_id);

-- Users can create tags
CREATE POLICY "Users can create tags" ON tags
  FOR INSERT WITH CHECK (auth.uid() = creator_id);

-- Users can update their own tags
CREATE POLICY "Users can update own tags" ON tags
  FOR UPDATE USING (auth.uid() = creator_id);

-- Users can delete their own tags
CREATE POLICY "Users can delete own tags" ON tags
  FOR DELETE USING (auth.uid() = creator_id);

-- ================================================================
-- TAG_MEMBERS POLICIES
-- ================================================================

-- Users can read members of their tags
CREATE POLICY "Users can read own tag members" ON tag_members
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM tags
      WHERE tags.id = tag_members.tag_id
        AND tags.creator_id = auth.uid()
    )
  );

-- Users can add members to their tags
CREATE POLICY "Users can add tag members" ON tag_members
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM tags
      WHERE tags.id = tag_members.tag_id
        AND tags.creator_id = auth.uid()
    )
  );

-- Users can remove members from their tags
CREATE POLICY "Users can remove tag members" ON tag_members
  FOR DELETE USING (
    EXISTS (
      SELECT 1 FROM tags
      WHERE tags.id = tag_members.tag_id
        AND tags.creator_id = auth.uid()
    )
  );

-- ================================================================
-- VOUCHES POLICIES
-- ================================================================

-- Users can read vouches they gave or received
CREATE POLICY "Users can read own vouches" ON vouches
  FOR SELECT USING (voucher_id = auth.uid() OR receiver_id = auth.uid());

-- Users can create vouches
CREATE POLICY "Users can create vouches" ON vouches
  FOR INSERT WITH CHECK (auth.uid() = voucher_id);

-- ================================================================
-- NOTIFICATIONS POLICIES
-- ================================================================

-- Users can read their own notifications
CREATE POLICY "Users can read own notifications" ON notifications
  FOR SELECT USING (auth.uid() = user_id);

-- System can create notifications (handled by triggers/functions)
CREATE POLICY "System can create notifications" ON notifications
  FOR INSERT WITH CHECK (true);

-- Users can update their own notifications (mark as read)
CREATE POLICY "Users can update own notifications" ON notifications
  FOR UPDATE USING (auth.uid() = user_id);

-- Users can delete their own notifications
CREATE POLICY "Users can delete own notifications" ON notifications
  FOR DELETE USING (auth.uid() = user_id);

-- ================================================================
-- CONVERSATIONS POLICIES
-- ================================================================

-- Users can read their own conversations
CREATE POLICY "Users can read own conversations" ON conversations
  FOR SELECT USING (participant_1_id = auth.uid() OR participant_2_id = auth.uid());

-- Users can create conversations
CREATE POLICY "Users can create conversations" ON conversations
  FOR INSERT WITH CHECK (participant_1_id = auth.uid() OR participant_2_id = auth.uid());

-- ================================================================
-- DIRECT_MESSAGES POLICIES
-- ================================================================

-- Users can read messages in their conversations
CREATE POLICY "Users can read own messages" ON direct_messages
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM conversations
      WHERE conversations.id = direct_messages.conversation_id
        AND (conversations.participant_1_id = auth.uid() OR conversations.participant_2_id = auth.uid())
    )
  );

-- Users can send messages in their conversations
CREATE POLICY "Users can send messages" ON direct_messages
  FOR INSERT WITH CHECK (
    auth.uid() = sender_id AND
    EXISTS (
      SELECT 1 FROM conversations
      WHERE conversations.id = direct_messages.conversation_id
        AND (conversations.participant_1_id = auth.uid() OR conversations.participant_2_id = auth.uid())
    )
  );

-- ================================================================
-- RECENT_EMOJIS POLICIES
-- ================================================================

-- Users can read their own recent emojis
CREATE POLICY "Users can read own recent emojis" ON recent_emojis
  FOR SELECT USING (auth.uid() = user_id);

-- Users can insert their own recent emojis
CREATE POLICY "Users can insert own recent emojis" ON recent_emojis
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Users can update their own recent emojis
CREATE POLICY "Users can update own recent emojis" ON recent_emojis
  FOR UPDATE USING (auth.uid() = user_id);

-- ================================================================
-- FUNCTIONS & TRIGGERS
-- ================================================================

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Triggers for updated_at
CREATE TRIGGER update_profiles_updated_at BEFORE UPDATE ON profiles
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_sessions_updated_at BEFORE UPDATE ON sessions
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_friend_requests_updated_at BEFORE UPDATE ON friend_requests
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Function to update conversation last_message_at
CREATE OR REPLACE FUNCTION update_conversation_timestamp()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE conversations
  SET last_message_at = NEW.created_at
  WHERE id = NEW.conversation_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_conversation_on_message AFTER INSERT ON direct_messages
  FOR EACH ROW EXECUTE FUNCTION update_conversation_timestamp();

-- ================================================================
-- INITIAL DATA / SEED DATA (Optional)
-- ================================================================

-- Pre-made skill tags (can be expanded)
-- These will be used in the frontend as dropdown options

-- Pre-made interest tags (can be expanded)
-- These will be used in the frontend as dropdown options

-- ================================================================
-- END OF SCHEMA
-- ================================================================
