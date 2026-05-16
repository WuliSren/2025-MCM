%% 清理工作空间
clear; clc; close all;
warning off all;
cd('C:\Users\LCY\Desktop\学习\课余\比赛\美赛\第二次训练题\mcm2025c\2025_Problem_C_Data\2025_Problem_C_Data');

%% 1. 加载数据文件
fprintf('开始加载数据...\n');

% 1.1 加载名帅数据
if exist('Great_Coach.xlsx', 'file')
    coach_table = readtable('Great_Coach.xlsx');
    coach_table.Properties.VariableNames = {'Name', 'Start', 'End', 'Country', 'Sport'};
    
    % 清理错误行
    bad_rows = false(height(coach_table), 1);
    for i = 1:height(coach_table)
        if ischar(coach_table.Name{i}) && strcmp(coach_table.Name{i}, 'Diving')
            bad_rows(i) = true;
        end
    end
    coach_table = coach_table(~bad_rows, :);
    
    fprintf('已加载名帅数据：%d条记录\n', height(coach_table));
else
    error('找不到文件：Great_Coach.xlsx');
end

% 1.2 加载奖牌数据
if exist('summerOly_medal_counts.csv', 'file')
    medal_table = readtable('summerOly_medal_counts.csv');
    fprintf('已加载奖牌数据：%d条记录\n', height(medal_table));
else
    error('找不到文件：summerOly_medal_counts.csv');
end

%% 2. 数据预处理
fprintf('\n开始数据预处理...\n');

% 2.1 创建奖牌得分变量
if ismember('Gold', medal_table.Properties.VariableNames)
    medal_table.Gold = double(medal_table.Gold);
    medal_table.Silver = double(medal_table.Silver);
    medal_table.Bronze = double(medal_table.Bronze);
    medal_table.Score = medal_table.Gold * 3 + medal_table.Silver * 2 + medal_table.Bronze;
    fprintf('已创建奖牌得分变量\n');
end

% 2.2 提取奥运会年份
olympic_years = unique(medal_table.Year);
fprintf('奥运会年份范围：%d - %d\n', min(olympic_years), max(olympic_years));

% 2.3 统一国家名称
if ismember('NOC', medal_table.Properties.VariableNames)
    medal_table.Country = medal_table.NOC;
end

% 2.4 标准化名帅数据中的国家名称
for i = 1:height(coach_table)
    % 确保Country和Sport是字符数组
    if ~ischar(coach_table.Country{i})
        coach_table.Country{i} = char(coach_table.Country{i});
    end
    if ~ischar(coach_table.Sport{i})
        coach_table.Sport{i} = char(coach_table.Sport{i});
    end
end

%% 3. 创建实验组数据 - 修改版本
fprintf('\n创建实验组数据...\n');

% 创建空的表结构 - 简化方法
experimental_data = table();

% 初始化所有列
experimental_data.ID = zeros(0, 1);
experimental_data.Year = zeros(0, 1);
experimental_data.Country = {};
experimental_data.Sport = {};
experimental_data.CoachName = {};
experimental_data.StartYear = zeros(0, 1);
experimental_data.EndYear = zeros(0, 1);
experimental_data.Treat = zeros(0, 1);
experimental_data.DuringCoach = zeros(0, 1);
experimental_data.PostCoach = zeros(0, 1);
experimental_data.PreCoach = zeros(0, 1);
experimental_data.Gold = zeros(0, 1);
experimental_data.Silver = zeros(0, 1);
experimental_data.Bronze = zeros(0, 1);
experimental_data.TotalMedals = zeros(0, 1);
experimental_data.Score = zeros(0, 1);
experimental_data.EventTime = zeros(0, 1);

exp_id = 1;

for i = 1:height(coach_table)
    coach = coach_table(i, :);
    start_year = double(coach.Start);
    end_year = double(coach.End);
    
    % 确保教练信息是字符数组
    coach_name = char(coach.Name{1});
    coach_country = char(coach.Country{1});
    coach_sport = char(coach.Sport{1});
    
    % 执教前3届
    pre_years = olympic_years(olympic_years < start_year);
    if length(pre_years) >= 3
        pre_years_selected = pre_years(end-2:end);
    elseif ~isempty(pre_years)
        pre_years_selected = pre_years;
    else
        pre_years_selected = [];
    end
    
    % 执教后3届
    post_years = olympic_years(olympic_years > end_year);
    if length(post_years) >= 3
        post_years_selected = post_years(1:3);
    elseif ~isempty(post_years)
        post_years_selected = post_years;
    else
        post_years_selected = [];
    end
    
    relevant_years = [pre_years_selected; post_years_selected];
    
    for j = 1:length(relevant_years)
        year = relevant_years(j);
        medal_idx = find(strcmp(medal_table.Country, coach_country) & medal_table.Year == year, 1);
        
        if ~isempty(medal_idx)
            % 直接构建表行数据
            new_row = table();
            new_row.ID = exp_id;
            new_row.Year = year;
            new_row.Country = {coach_country};  % 用cell包装
            new_row.Sport = {coach_sport};      % 用cell包装
            new_row.CoachName = {coach_name};   % 用cell包装
            new_row.StartYear = start_year;
            new_row.EndYear = end_year;
            new_row.Treat = 1;
            
            if year >= start_year && year <= end_year
                new_row.DuringCoach = 1;
                new_row.PostCoach = 0;
                new_row.PreCoach = 0;
            elseif year > end_year
                new_row.DuringCoach = 0;
                new_row.PostCoach = 1;
                new_row.PreCoach = 0;
            else
                new_row.DuringCoach = 0;
                new_row.PostCoach = 0;
                new_row.PreCoach = 1;
            end
            
            new_row.Gold = medal_table.Gold(medal_idx);
            new_row.Silver = medal_table.Silver(medal_idx);
            new_row.Bronze = medal_table.Bronze(medal_idx);
            new_row.TotalMedals = medal_table.Total(medal_idx);
            new_row.Score = medal_table.Score(medal_idx);
            new_row.EventTime = year - start_year;
            
            % 将新行添加到实验组数据
            experimental_data = [experimental_data; new_row];
            exp_id = exp_id + 1;
        end
    end
end

fprintf('实验组创建完成：%d个观测\n', height(experimental_data));

%% 4. 创建对照组数据 - 修改版本
fprintf('\n创建对照组数据...\n');

% 从奖牌数据获取国家
control_countries = unique(medal_table.Country);
% 从实验组获取项目
control_sports = unique(experimental_data.Sport);

% 创建空的对照组表结构 - 简化方法
control_data = table();

% 初始化所有列（与实验组相同结构）
control_data.ID = zeros(0, 1);
control_data.Year = zeros(0, 1);
control_data.Country = {};
control_data.Sport = {};
control_data.CoachName = {};
control_data.StartYear = zeros(0, 1);
control_data.EndYear = zeros(0, 1);
control_data.Treat = zeros(0, 1);
control_data.DuringCoach = zeros(0, 1);
control_data.PostCoach = zeros(0, 1);
control_data.PreCoach = zeros(0, 1);
control_data.Gold = zeros(0, 1);
control_data.Silver = zeros(0, 1);
control_data.Bronze = zeros(0, 1);
control_data.TotalMedals = zeros(0, 1);
control_data.Score = zeros(0, 1);
control_data.EventTime = zeros(0, 1);

ctrl_id = 1;
num_control_samples = min(200, length(control_countries) * length(control_sports) * 2);
created = 0;
attempts = 0;

while created < num_control_samples && attempts < num_control_samples * 5
    attempts = attempts + 1;
    
    country_idx = randi(length(control_countries));
    sport_idx = randi(length(control_sports));
    year_idx = randi(length(olympic_years));
    
    country = control_countries{country_idx};
    sport = control_sports{sport_idx};
    year = olympic_years(year_idx);
    
    % 检查是否已经在实验组中
    is_experimental = false;
    if height(experimental_data) > 0
        exp_countries = cellfun(@char, experimental_data.Country, 'UniformOutput', false);
        exp_sports = cellfun(@char, experimental_data.Sport, 'UniformOutput', false);
        is_experimental = any(strcmp(exp_countries, country) & strcmp(exp_sports, sport));
    end
    
    if ~is_experimental
        medal_idx = find(strcmp(medal_table.Country, country) & medal_table.Year == year, 1);
        
        if ~isempty(medal_idx)
            % 直接构建表行数据
            new_row = table();
            new_row.ID = ctrl_id + 10000;
            new_row.Year = year;
            new_row.Country = {country};  % 用cell包装
            new_row.Sport = {sport};      % 用cell包装
            new_row.CoachName = {'None'}; % 用cell包装
            new_row.StartYear = NaN;
            new_row.EndYear = NaN;
            new_row.Treat = 0;
            
            rand_period = randi(3) - 1;
            if rand_period == 0
                new_row.DuringCoach = 0;
                new_row.PostCoach = 0;
                new_row.PreCoach = 1;
            elseif rand_period == 1
                new_row.DuringCoach = 1;
                new_row.PostCoach = 0;
                new_row.PreCoach = 0;
            else
                new_row.DuringCoach = 0;
                new_row.PostCoach = 1;
                new_row.PreCoach = 0;
            end
            
            new_row.Gold = medal_table.Gold(medal_idx);
            new_row.Silver = medal_table.Silver(medal_idx);
            new_row.Bronze = medal_table.Bronze(medal_idx);
            new_row.TotalMedals = medal_table.Total(medal_idx);
            new_row.Score = medal_table.Score(medal_idx);
            new_row.EventTime = randi([-3, 3]);
            
            % 将新行添加到对照组数据
            control_data = [control_data; new_row];
            ctrl_id = ctrl_id + 1;
            created = created + 1;
        end
    end
end

fprintf('对照组创建完成：%d个观测\n', height(control_data));
%% 5. 合并数据并计算历史得分
fprintf('\n合并数据并准备分析...\n');

% 确保两个表结构一致
all_data = [experimental_data; control_data];

% 为所有数据添加历史得分（重要！）
fprintf('计算历史得分控制变量...\n');
all_data.HistoricalScore = zeros(height(all_data), 1);
all_data.PreMeanScore = zeros(height(all_data), 1);

% 对于实验组数据，计算执教前平均得分
for i = 1:height(coach_table)
    coach = coach_table(i, :);
    start_year = double(coach.Start);
    coach_country = char(coach.Country{1});
    coach_sport = char(coach.Sport{1});
    
    % 找到该教练的所有数据
    coach_mask = strcmp(all_data.Country, coach_country) & ...
                 strcmp(all_data.Sport, coach_sport);
    
    if any(coach_mask)
        % 执教前的得分
        pre_mask = coach_mask & (all_data.Year < start_year);
        if sum(pre_mask) > 0
            pre_mean = mean(all_data.Score(pre_mask));
        else
            % 如果没有执教前数据，使用该教练所有数据的平均
            pre_mean = mean(all_data.Score(coach_mask));
        end
        
        % 赋值
        all_data.HistoricalScore(coach_mask) = pre_mean;
        all_data.PreMeanScore(coach_mask) = pre_mean;
    end
end

% 对于对照组数据，使用该国家-项目组合的历史平均
unique_countries = unique(all_data.Country);
unique_sports = unique(all_data.Sport);

for i = 1:length(unique_countries)
    country = unique_countries{i};
    for j = 1:length(unique_sports)
        sport = unique_sports{j};
        
        % 找到该国家-项目的所有数据
        mask = strcmp(all_data.Country, country) & strcmp(all_data.Sport, sport);
        
        if sum(mask) > 0
            % 如果是对照组且还未赋值
            ctrl_mask = mask & (all_data.Treat == 0) & (all_data.HistoricalScore == 0);
            if sum(ctrl_mask) > 0
                % 使用该组合的所有历史数据平均
                all_years = all_data.Year(mask);
                if length(all_years) > 1
                    hist_mean = mean(all_data.Score(mask));
                    all_data.HistoricalScore(ctrl_mask) = hist_mean;
                    all_data.PreMeanScore(ctrl_mask) = hist_mean;
                end
            end
        end
    end
end

% 如果还有未赋值的，使用总体平均
unassigned = all_data.HistoricalScore == 0;
if sum(unassigned) > 0
    overall_mean = mean(all_data.Score);
    all_data.HistoricalScore(unassigned) = overall_mean;
    all_data.PreMeanScore(unassigned) = overall_mean;
end

% 创建DDD变量
team_sports = {'Basketball', 'Football', 'Volleyball'};
all_data.IsTeamSport = zeros(height(all_data), 1);

% 将Sport从cell转换为char数组进行比较
sport_chars = cellfun(@char, all_data.Sport, 'UniformOutput', false);

for i = 1:height(all_data)
    if any(strcmp(team_sports, sport_chars{i}))
        all_data.IsTeamSport(i) = 1;
    end
end

% 创建交互项
all_data.Treat_Post = all_data.Treat .* all_data.PostCoach;
all_data.Treat_Team = all_data.Treat .* all_data.IsTeamSport;
all_data.Post_Team = all_data.PostCoach .* all_data.IsTeamSport;
all_data.Treat_Post_Team = all_data.Treat .* all_data.PostCoach .* all_data.IsTeamSport;

fprintf('数据合并完成，总观测数：%d\n', height(all_data));
fprintf('已添加历史得分控制变量\n');

%% 然后继续原来的第6步（DDD回归）和第7步（事件研究）

%% 6. DDD回归分析
fprintf('\n========== 开始DDD回归分析 ==========\n');

% 检查是否有足够数据
if height(all_data) < 20
    error('数据量不足，无法进行回归分析');
end

Y = all_data.Score;
X_ddd = [ones(height(all_data), 1), ...
         all_data.Treat, ...
         all_data.PostCoach, ...
         all_data.IsTeamSport, ...
         all_data.Treat_Post, ...
         all_data.Treat_Team, ...
         all_data.Post_Team, ...
         all_data.Treat_Post_Team];

fprintf('进行DDD回归...\n');
[beta_ddd, beta_se, beta_t, beta_p] = regress_with_stats(Y, X_ddd);

% 显示结果
fprintf('\n=== DDD回归结果 ===\n');
fprintf('变量\t\t\t系数\t\t标准误\t\tt值\t\tp值\n');
fprintf('----------------------------------------------------------------\n');

ddd_var_names = {'常数项', 'Treat', 'Post', 'TeamSport', 'Treat×Post', 'Treat×Team', 'Post×Team', 'Treat×Post×Team'};
for i = 1:length(ddd_var_names)
    if length(ddd_var_names{i}) < 12
        fprintf('%-15s\t%8.4f\t%8.4f\t%8.4f\t%8.4f\n', ...
                ddd_var_names{i}, beta_ddd(i), beta_se(i), beta_t(i), beta_p(i));
    else
        fprintf('%-20s\t%8.4f\t%8.4f\t%8.4f\t%8.4f\n', ...
                ddd_var_names{i}, beta_ddd(i), beta_se(i), beta_t(i), beta_p(i));
    end
end

% 解释结果
ddd_effect = beta_ddd(8);
ddd_se = beta_se(8);
ddd_p = beta_p(8);
fprintf('\n三重差分系数 (Treat×Post×Team) = %.4f\n', ddd_effect);
fprintf('标准误 = %.4f, p值 = %.4f\n', ddd_se, ddd_p);

if ddd_p < 0.05
    fprintf('结论：名帅对团体项目和个人项目的效应存在显著差异\n');
else
    fprintf('结论：名帅效应在不同类型项目中无显著差异\n');
end

%% 7. 改进的事件研究分析 - 修正时间趋势问题
fprintf('\n========== 开始改进的事件研究分析 ==========\n');

% 使用all_data中的历史得分（我们已经计算过了）
event_data = experimental_data;

% 确保event_data也有HistoricalScore
% 从all_data中提取对应的HistoricalScore
event_data.HistoricalScore = zeros(height(event_data), 1);
for i = 1:height(event_data)
    country = char(event_data.Country{i});
    sport = char(event_data.Sport{i});
    year = event_data.Year(i);
    
    % 在all_data中找到对应的行
    idx = find(strcmp(all_data.Country, country) & ...
               strcmp(all_data.Sport, sport) & ...
               all_data.Year == year, 1);
    
    if ~isempty(idx)
        event_data.HistoricalScore(i) = all_data.HistoricalScore(idx);
    end
end

% 如果还有缺失值，使用平均数
missing_idx = event_data.HistoricalScore == 0;
if sum(missing_idx) > 0
    event_data.HistoricalScore(missing_idx) = mean(all_data.HistoricalScore);
end

% 添加时间趋势变量
event_data.YearCentered = event_data.Year - 2000;  % 以2000年为中心
event_data.YearSquared = event_data.YearCentered.^2;

fprintf('已为实验组数据添加历史得分和时间趋势控制变量\n');

%% 7.1 双重差分方法：实验组vs对照组
fprintf('\n=== 第二步：双重差分分析（实验组 vs 对照组） ===\n');

% 准备双重差分数据
dd_data = all_data;

% 为all_data添加YearCentered和YearSquared（如果还没有）
if ~ismember('YearCentered', dd_data.Properties.VariableNames)
    dd_data.YearCentered = dd_data.Year - 2000;  % 以2000年为中心
    dd_data.YearSquared = dd_data.YearCentered.^2;
end

% 创建双重差分虚拟变量
dd_data.PostPeriod = dd_data.PostCoach;  % 执教后=1，执教前=0
dd_data.DID_Term = dd_data.Treat .* dd_data.PostPeriod;

% 第一步：基本双重差分（控制项目基础）
fprintf('\n1. 基本双重差分模型（控制历史得分）\n');
Y_dd = dd_data.Score;
X_dd = [ones(height(dd_data), 1), ...
        dd_data.Treat, ...
        dd_data.PostPeriod, ...
        dd_data.HistoricalScore, ...  % 控制项目基础
        dd_data.YearCentered, ...     % 控制时间趋势
        dd_data.YearSquared, ...      % 控制非线性时间趋势
        dd_data.DID_Term];

[beta_dd, se_dd, t_dd, p_dd] = regress_with_stats(Y_dd, X_dd);

fprintf('变量\t\t\t系数\t\t标准误\t\tp值\n');
fprintf('----------------------------------------------------------------\n');
dd_var_names = {'常数项', 'Treat', 'Post', 'HistoricalScore', 'YearCentered', 'YearSquared', 'Treat×Post'};
for i = 1:length(dd_var_names)
    if length(dd_var_names{i}) < 12
        fprintf('%-15s\t%8.4f\t%8.4f\t%8.4f\n', ...
                dd_var_names{i}, beta_dd(i), se_dd(i), p_dd(i));
    else
        fprintf('%-18s\t%8.4f\t%8.4f\t%8.4f\n', ...
                dd_var_names{i}, beta_dd(i), se_dd(i), p_dd(i));
    end
end

% 解释双重差分结果
did_effect = beta_dd(7);
did_p = p_dd(7);
fprintf('\n双重差分系数 (Treat×Post) = %.4f (p=%.4f)\n', did_effect, did_p);
if did_p < 0.05
    fprintf('结论：名帅效应在控制时间趋势和历史得分后仍然显著\n');
    
    % 转换为实际奖牌数
    fprintf('名帅的真实贡献：\n');
    fprintf('  - 奖牌得分增加：%.2f分/届\n', did_effect);
    fprintf('  - 相当于金牌：%.1f枚/届\n', did_effect / 3);
    fprintf('  - 相当于银牌：%.1f枚/届\n', did_effect / 2);
    fprintf('  - 相当于铜牌：%.1f枚/届\n', did_effect);
    
    % 估算长期贡献（假设执教后影响3届奥运会）
    long_term_effect = did_effect * 3;
    fprintf('\n长期贡献（3届奥运会，12年）：\n');
    fprintf('  - 总得分增加：%.2f分\n', long_term_effect);
    fprintf('  - 相当于金牌：%.1f枚\n', long_term_effect / 3);
else
    fprintf('结论：名帅效应在控制时间趋势和历史得分后不再显著\n');
end


%% 10. 生成最终报告
fprintf('\n========== 最终分析报告 ==========\n');
fprintf('============================================================\n');
fprintf('          名帅对奥运成绩影响的因果推断报告\n');
fprintf('============================================================\n');

fprintf('\n一、核心发现\n');
fprintf('   1. 名帅真实效应（双重差分估计）：%.2f 奖牌得分/届\n', did_effect);
fprintf('   2. 统计显著性：p = %.4f\n', did_p);

if did_p < 0.05
    fprintf('   3. 效应解释：名帅使执教项目每届奥运会多获得 %.1f 分\n', did_effect);
    fprintf('     相当于：%.1f 金牌 或 %.1f 银牌 或 %.1f 铜牌\n', ...
           did_effect/3, did_effect/2, did_effect);
end

fprintf('\n二、方法说明\n');
fprintf('   1. 双重差分方法：对比实验组（名帅项目）和对照组\n');
fprintf('   2. 控制变量：历史得分、时间趋势、非线性趋势\n');
fprintf('   3. 解决了原始分析中时间趋势与名帅效应的混淆问题\n');

%% 辅助函数
function [beta, se, t_stats, p_values] = regress_with_stats(Y, X)
    n = length(Y);
    k = size(X, 2);
    
    % 检查X是否满秩
    if rank(X) < k
        fprintf('警告：设计矩阵不满秩，可能存在多重共线性\n');
        % 使用伪逆
        beta = pinv(X) * Y;
    else
        beta = (X' * X) \ (X' * Y);
    end
    
    residuals = Y - X * beta;
    RSS = sum(residuals.^2);
    MSE = RSS / (n - k);
    
    % 计算标准误
    try
        cov_beta = MSE * inv(X' * X);
        se = sqrt(diag(cov_beta));
    catch
        % 如果矩阵不可逆，使用伪逆
        se = sqrt(MSE * diag(pinv(X' * X)));
    end
    
    t_stats = beta ./ se;
    p_values = 2 * (1 - tcdf(abs(t_stats), n - k));
end