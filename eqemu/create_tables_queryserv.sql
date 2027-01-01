--
-- Table structure for table `player_event_aa_purchase`
--

DROP TABLE IF EXISTS `player_event_aa_purchase`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_aa_purchase` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `aa_ability_id` int(11) DEFAULT 0,
  `cost` int(11) DEFAULT 0,
  `previous_id` int(11) DEFAULT 0,
  `next_id` int(11) DEFAULT 0,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  KEY `created_at` (`created_at`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=latin1 COLLATE=latin1_swedish_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_killed_npc`
--

DROP TABLE IF EXISTS `player_event_killed_npc`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_killed_npc` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `npc_id` int(10) unsigned DEFAULT 0,
  `npc_name` varchar(64) DEFAULT NULL,
  `combat_time_seconds` int(10) unsigned DEFAULT 0,
  `total_damage_per_second_taken` bigint(20) unsigned DEFAULT 0,
  `total_heal_per_second_taken` bigint(20) unsigned DEFAULT 0,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  KEY `npc_id` (`npc_id`) USING BTREE,
  KEY `created_at` (`created_at`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=latin1 COLLATE=latin1_swedish_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_killed_named_npc`
--

DROP TABLE IF EXISTS `player_event_killed_named_npc`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_killed_named_npc` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `npc_id` int(10) unsigned DEFAULT 0,
  `npc_name` varchar(64) DEFAULT NULL,
  `combat_time_seconds` int(10) unsigned DEFAULT 0,
  `total_damage_per_second_taken` bigint(20) unsigned DEFAULT 0,
  `total_heal_per_second_taken` bigint(20) unsigned DEFAULT 0,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  KEY `npc_id` (`npc_id`) USING BTREE,
  KEY `created_at` (`created_at`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=latin1 COLLATE=latin1_swedish_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_killed_raid_npc`
--

DROP TABLE IF EXISTS `player_event_killed_raid_npc`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_killed_raid_npc` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `npc_id` int(10) unsigned DEFAULT 0,
  `npc_name` varchar(64) DEFAULT NULL,
  `combat_time_seconds` int(10) unsigned DEFAULT 0,
  `total_damage_per_second_taken` bigint(20) unsigned DEFAULT 0,
  `total_heal_per_second_taken` bigint(20) unsigned DEFAULT 0,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  KEY `npc_id` (`npc_id`) USING BTREE,
  KEY `created_at` (`created_at`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=latin1 COLLATE=latin1_swedish_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_log_settings`
--

DROP TABLE IF EXISTS `player_event_log_settings`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_log_settings` (
  `id` bigint(20) NOT NULL,
  `event_name` varchar(100) DEFAULT NULL,
  `event_enabled` tinyint(1) DEFAULT NULL,
  `retention_days` int(11) DEFAULT 0,
  `discord_webhook_id` int(11) DEFAULT 0,
  `etl_enabled` tinyint(1) unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_logs`
--

DROP TABLE IF EXISTS `player_event_logs`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_logs` (
  `id` bigint(20) NOT NULL AUTO_INCREMENT,
  `account_id` bigint(20) DEFAULT NULL,
  `character_id` bigint(20) DEFAULT NULL,
  `zone_id` int(11) DEFAULT NULL,
  `instance_id` int(11) DEFAULT NULL,
  `x` float DEFAULT NULL,
  `y` float DEFAULT NULL,
  `z` float DEFAULT NULL,
  `heading` float DEFAULT NULL,
  `event_type_id` int(11) DEFAULT NULL,
  `event_type_name` varchar(255) DEFAULT NULL,
  `event_data` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL CHECK (json_valid(`event_data`)),
  `etl_table_id` bigint(20) NOT NULL DEFAULT 0,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `event_created_at` (`event_type_id`,`created_at`),
  KEY `zone_id` (`zone_id`),
  KEY `character_id` (`character_id`,`zone_id`) USING BTREE,
  KEY `created_at` (`created_at`),
  KEY `idx_event_type_char_id` (`event_type_id`,`character_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci ROW_FORMAT=COMPRESSED;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_loot_items`
--

DROP TABLE IF EXISTS `player_event_loot_items`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_loot_items` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `item_id` int(10) unsigned DEFAULT NULL,
  `item_name` varchar(64) DEFAULT NULL,
  `charges` int(11) DEFAULT NULL,
  `augment_1_id` int(10) unsigned DEFAULT 0,
  `augment_2_id` int(10) unsigned DEFAULT 0,
  `augment_3_id` int(10) unsigned DEFAULT 0,
  `augment_4_id` int(10) unsigned DEFAULT 0,
  `augment_5_id` int(10) unsigned DEFAULT 0,
  `augment_6_id` int(10) unsigned DEFAULT 0,
  `npc_id` int(10) unsigned DEFAULT NULL,
  `corpse_name` varchar(64) DEFAULT NULL,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  KEY `item_id_npc_id` (`item_id`,`npc_id`) USING BTREE,
  KEY `created_at` (`created_at`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=latin1 COLLATE=latin1_swedish_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_merchant_purchase`
--

DROP TABLE IF EXISTS `player_event_merchant_purchase`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_merchant_purchase` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `npc_id` int(10) unsigned DEFAULT 0,
  `merchant_name` varchar(64) DEFAULT NULL,
  `merchant_type` int(10) unsigned DEFAULT 0,
  `item_id` int(10) unsigned DEFAULT 0,
  `item_name` varchar(64) DEFAULT NULL,
  `charges` int(11) DEFAULT 0,
  `cost` int(10) unsigned DEFAULT 0,
  `alternate_currency_id` int(10) unsigned DEFAULT 0,
  `player_money_balance` bigint(20) unsigned DEFAULT 0,
  `player_currency_balance` bigint(20) unsigned DEFAULT 0,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  KEY `item_id_npc_id` (`item_id`,`npc_id`) USING BTREE,
  KEY `created_at` (`created_at`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=latin1 COLLATE=latin1_swedish_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_merchant_sell`
--

DROP TABLE IF EXISTS `player_event_merchant_sell`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_merchant_sell` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `npc_id` int(10) unsigned DEFAULT 0,
  `merchant_name` varchar(64) DEFAULT NULL,
  `merchant_type` int(10) unsigned DEFAULT 0,
  `item_id` int(10) unsigned DEFAULT 0,
  `item_name` varchar(64) DEFAULT NULL,
  `charges` int(11) DEFAULT 0,
  `cost` int(10) unsigned DEFAULT 0,
  `alternate_currency_id` int(10) unsigned DEFAULT 0,
  `player_money_balance` bigint(20) unsigned DEFAULT 0,
  `player_currency_balance` bigint(20) unsigned DEFAULT 0,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  KEY `item_id_npc_id` (`item_id`,`npc_id`) USING BTREE,
  KEY `created_at` (`created_at`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=latin1 COLLATE=latin1_swedish_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_npc_handin`
--

DROP TABLE IF EXISTS `player_event_npc_handin`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_npc_handin` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `npc_id` int(10) unsigned DEFAULT 0,
  `npc_name` varchar(64) DEFAULT NULL,
  `handin_copper` bigint(20) unsigned DEFAULT 0,
  `handin_silver` bigint(20) unsigned DEFAULT 0,
  `handin_gold` bigint(20) unsigned DEFAULT 0,
  `handin_platinum` bigint(20) unsigned DEFAULT 0,
  `return_copper` bigint(20) unsigned DEFAULT 0,
  `return_silver` bigint(20) unsigned DEFAULT 0,
  `return_gold` bigint(20) unsigned DEFAULT 0,
  `return_platinum` bigint(20) unsigned DEFAULT 0,
  `is_quest_handin` tinyint(3) unsigned DEFAULT 0,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  KEY `npc_id_is_quest_handin` (`npc_id`,`is_quest_handin`) USING BTREE,
  KEY `created_at` (`created_at`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=latin1 COLLATE=latin1_swedish_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_npc_handin_entries`
--

DROP TABLE IF EXISTS `player_event_npc_handin_entries`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_npc_handin_entries` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `player_event_npc_handin_id` bigint(20) unsigned NOT NULL DEFAULT 0,
  `type` int(10) unsigned DEFAULT NULL,
  `item_id` int(10) unsigned NOT NULL DEFAULT 0,
  `charges` int(11) NOT NULL DEFAULT 0,
  `evolve_level` int(10) unsigned NOT NULL DEFAULT 0,
  `evolve_amount` bigint(20) unsigned NOT NULL DEFAULT 0,
  `augment_1_id` int(10) unsigned NOT NULL DEFAULT 0,
  `augment_2_id` int(10) unsigned NOT NULL DEFAULT 0,
  `augment_3_id` int(10) unsigned NOT NULL DEFAULT 0,
  `augment_4_id` int(10) unsigned NOT NULL DEFAULT 0,
  `augment_5_id` int(10) unsigned NOT NULL DEFAULT 0,
  `augment_6_id` int(10) unsigned NOT NULL DEFAULT 0,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  KEY `type_item_id` (`type`,`item_id`) USING BTREE,
  KEY `player_event_npc_handin_id` (`player_event_npc_handin_id`) USING BTREE,
  KEY `created_at` (`created_at`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=latin1 COLLATE=latin1_swedish_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_speech`
--

DROP TABLE IF EXISTS `player_event_speech`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_speech` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `to_char_id` varchar(64) DEFAULT NULL,
  `from_char_id` varchar(64) DEFAULT NULL,
  `guild_id` int(10) unsigned DEFAULT 0,
  `type` int(10) unsigned DEFAULT 0,
  `min_status` int(10) unsigned DEFAULT 0,
  `message` longtext DEFAULT NULL,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  KEY `to_char_id_from_char_id` (`to_char_id`,`from_char_id`) USING BTREE,
  KEY `created_at` (`created_at`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=latin1 COLLATE=latin1_swedish_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_trade`
--

DROP TABLE IF EXISTS `player_event_trade`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_trade` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `char1_id` int(10) unsigned DEFAULT 0,
  `char2_id` int(10) unsigned DEFAULT 0,
  `char1_copper` bigint(20) unsigned DEFAULT 0,
  `char1_silver` bigint(20) unsigned DEFAULT 0,
  `char1_gold` bigint(20) unsigned DEFAULT 0,
  `char1_platinum` bigint(20) unsigned DEFAULT 0,
  `char2_copper` bigint(20) unsigned DEFAULT 0,
  `char2_silver` bigint(20) unsigned DEFAULT 0,
  `char2_gold` bigint(20) unsigned DEFAULT 0,
  `char2_platinum` bigint(20) unsigned DEFAULT 0,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  KEY `char1_id_char2_id` (`char1_id`,`char2_id`) USING BTREE,
  KEY `created_at` (`created_at`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=latin1 COLLATE=latin1_swedish_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `player_event_trade_entries`
--

DROP TABLE IF EXISTS `player_event_trade_entries`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_event_trade_entries` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `player_event_trade_id` bigint(20) unsigned DEFAULT 0,
  `char_id` int(10) unsigned DEFAULT 0,
  `slot` smallint(6) DEFAULT 0,
  `item_id` int(10) unsigned DEFAULT 0,
  `charges` smallint(6) DEFAULT 0,
  `augment_1_id` int(10) unsigned DEFAULT 0,
  `augment_2_id` int(10) unsigned DEFAULT 0,
  `augment_3_id` int(10) unsigned DEFAULT 0,
  `augment_4_id` int(10) unsigned DEFAULT 0,
  `augment_5_id` int(10) unsigned DEFAULT 0,
  `augment_6_id` int(10) unsigned DEFAULT 0,
  `in_bag` tinyint(4) DEFAULT 0,
  `created_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  KEY `player_event_trade_id` (`player_event_trade_id`) USING BTREE,
  KEY `created_at` (`created_at`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=latin1 COLLATE=latin1_swedish_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
