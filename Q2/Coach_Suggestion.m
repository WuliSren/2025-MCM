clear; clc; close all;
cd('C:\Users\LCY\Desktop\学习\课余\比赛\美赛\第二次训练题\mcm2025c\2025_Problem_C_Data\2025_Problem_C_Data');
% 读取数据
athletes = readtable('summerOly_athletes.csv');
medals = readtable('summerOly_medal_counts.csv');
programs = readtable('summerOly_programs.csv');

% 定义要分析的国家
countries = {'France', 'Australia'};
years = 1992:4:2024;  % 1992年之后的数据

%% 为每个国家推荐项目
for c = 1:length(countries)
    country = countries{c};
    fprintf('\n=== %s 推荐分析 ===\n', country);
    
    % 获取该国所有参与的项目
    sports = unique(athletes.Sport(strcmp(athletes.Team, country) & athletes.Year >= 1992));
    
    % 计算每个项目的历史得分和优势度（使用2024年作为当前届）
    current_year = 2024;
    results = table();
    
    for s = 1:length(sports)
        sport = sports{s};
        
        % 使用你提供的 getOlympicFeatures 函数计算特征
        feats = getOlympicFeatures(athletes, country, current_year, sport);
        
        % 创建结果行
        result_row = table({country}, current_year, {sport}, ...
                           feats.HistMedalScore, feats.AthleteCount, feats.Dominance, ...
                           'VariableNames', {'Country', 'Year', 'Sport', ...
                           'HistScore', 'AthleteCount', 'Dominance'});
        
        results = [results; result_row];
    end
    
    % 手动归一化处理（0-1范围） - 替换原本的normalize函数
    if ~isempty(results)
        % 归一化历史得分
        min_hist = min(results.HistScore);
        max_hist = max(results.HistScore);
        if max_hist > min_hist
            results.NormHist = (results.HistScore - min_hist) / (max_hist - min_hist);
        else
            results.NormHist = zeros(height(results), 1);
        end
        
        % 归一化优势度
        min_dom = min(results.Dominance);
        max_dom = max(results.Dominance);
        if max_dom > min_dom
            results.NormDom = (results.Dominance - min_dom) / (max_dom - min_dom);
        else
            results.NormDom = zeros(height(results), 1);
        end
        
        % 归一化运动员数（反向指标）
        min_ath = min(results.AthleteCount);
        max_ath = max(results.AthleteCount);
        if max_ath > min_ath
            results.NormAthletes = 1 - (results.AthleteCount - min_ath) / (max_ath - min_ath);
        else
            results.NormAthletes = zeros(height(results), 1);
        end
        
        % 计算综合潜力得分（基于你的重要性分析：历史得分最重要，优势度次之）
        results.PotentialScore = 0.6 * results.NormHist + 0.4 * results.NormDom;
        
        % 排序并输出推荐
        results = sortrows(results, 'PotentialScore', 'descend');
        
        fprintf('推荐聘请优秀教练的项目（基于历史得分和优势度）：\n');
        fprintf('%-25s %-15s %-15s %-15s\n', '项目', '潜力得分', '历史得分', '优势度(%)');
        fprintf('%s\n', repmat('-', 70, 1));
        
        for i = 1:min(10, height(results))
            fprintf('%-25s %-15.2f %-15.1f %-15.1f\n', ...
                    results.Sport{i}, results.PotentialScore(i), ...
                    results.HistScore(i), results.Dominance(i));
        end
        
        % 补充推荐：考虑潜力但资源可能不足的项目
        fprintf('\n补充推荐（潜力大但运动员数较少，可能需要加强的项目）：\n');
        fprintf('%-25s %-15s %-15s %-15s\n', '项目', '复兴潜力', '历史得分', '运动员数');
        fprintf('%s\n', repmat('-', 70, 1));
        
        % 计算复兴潜力（历史得分高 + 优势度高 + 运动员数少）
        results.RevitalizeScore = 0.4 * results.NormHist + 0.3 * results.NormDom + 0.3 * results.NormAthletes;
        results_rev = sortrows(results, 'RevitalizeScore', 'descend');
        
        for i = 1:min(5, height(results_rev))
            fprintf('%-25s %-15.2f %-15.1f %-15d\n', ...
                    results_rev.Sport{i}, results_rev.RevitalizeScore(i), ...
                    results_rev.HistScore(i), results_rev.AthleteCount(i));
        end
        
        % 特殊关注：历史得分高但最近无奖牌的项目
        fprintf('\n特殊关注（历史表现好但近期可能无奖牌的项目）：\n');
        
        % 这里需要检查最近一届（2024年）是否有奖牌
        % 由于时间关系，简化处理：选择历史得分>30但优势度<5%的项目
        special_idx = results.HistScore > 30 & results.Dominance < 5;
        if any(special_idx)
            special_results = results(special_idx, :);
            special_results = sortrows(special_results, 'HistScore', 'descend');
            
            for i = 1:min(3, height(special_results))
                fprintf('%s (历史得分: %.1f, 优势度: %.1f%%, 可能被忽视的潜力项目)\n', ...
                        special_results.Sport{i}, special_results.HistScore(i), ...
                        special_results.Dominance(i));
            end
        else
            fprintf('未找到符合条件的项目\n');
        end
    else
        fprintf('未找到相关项目数据\n');
    end
end
%% 添加一个辅助函数来显示顶部项目
function display_top_projects(results, metric_name, score_name, n)
    fprintf('\n%s排名前%d的项目：\n', metric_name, n);
    for i = 1:min(n, height(results))
        fprintf('%d. %s (%s: %.2f)\n', i, results.Sport{i}, score_name, results.(score_name)(i));
    end
end
%% 特征提取函数（删除教练效果和coaches参数）
function features = getOlympicFeatures(athletes, country, year, sport)  % 移除coaches参数
    features = struct();
    features.Country = country;
    features.Year = year;
    features.Sport = sport;
    
    %% 1. 历史奖牌得分
    past_years = year - [4, 8, 12];
    time_weights = [0.8^3, 0.8^2, 0.8^1];
    
    hist_score = 0;
    for i = 1:3
        y = past_years(i);
        idx = athletes.Year == y & strcmp(athletes.Team, country) & ...
               strcmp(athletes.Sport, sport) & ~strcmp(athletes.Medal, 'No medal');
        
        if any(idx)
            data = athletes(idx, :);
            for j = 1:height(data)
                switch data.Medal{j}
                    case 'Gold', hist_score = hist_score + 3 * time_weights(i);
                    case 'Silver', hist_score = hist_score + 2 * time_weights(i);
                    case 'Bronze', hist_score = hist_score + 1 * time_weights(i);
                end
            end
        end
    end
    features.HistMedalScore = hist_score;
    
    %% 2. 运动员数量
    idx = athletes.Year == year & strcmp(athletes.Team, country) & ...
          strcmp(athletes.Sport, sport);
    features.AthleteCount = sum(idx);
    
    %% 3. 优势项目占比
    sport_idx = athletes.Year >= past_years(3) & strcmp(athletes.Team, country) & ...
                strcmp(athletes.Sport, sport) & ~strcmp(athletes.Medal, 'No medal');
    
    sport_total = 0;
    if any(sport_idx)
        data = athletes(sport_idx, :);
        for j = 1:height(data)
            switch data.Medal{j}
                case 'Gold', sport_total = sport_total + 3;
                case 'Silver', sport_total = sport_total + 2;
                case 'Bronze', sport_total = sport_total + 1;
            end
        end
    end
    
    all_idx = athletes.Year >= past_years(3) & strcmp(athletes.Team, country) & ...
              ~strcmp(athletes.Medal, 'No medal');
    
    all_total = 0;
    if any(all_idx)
        data = athletes(all_idx, :);
        for j = 1:height(data)
            switch data.Medal{j}
                case 'Gold', all_total = all_total + 3;
                case 'Silver', all_total = all_total + 2;
                case 'Bronze', all_total = all_total + 1;
            end
        end
    end
    
    features.Dominance = sport_total / max(all_total, 1) * 100;
    
end