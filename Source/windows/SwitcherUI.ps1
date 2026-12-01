# SPDX-License-Identifier: AGPL-3.0-only
# WANHE://GUARD - Windows Fail-Closed Anti-Ban Terminal Console (WPF)
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$BASE = "$env:USERPROFILE\.claude-switcher"
$CORE = "$BASE\claude-switch.ps1"
$firstLaunchPending = Join-Path $BASE 'launcher-setup.pending'

$sharedStyles = @"
        <SolidColorBrush x:Key="VoidBrush" Color="#FF05070A"/>
        <SolidColorBrush x:Key="RailBrush" Color="#FF070A0F"/>
        <SolidColorBrush x:Key="PanelBrush" Color="#FF0A0E14"/>
        <SolidColorBrush x:Key="ConsoleBrush" Color="#FF030508"/>
        <SolidColorBrush x:Key="WireBrush" Color="#FF182824"/>
        <SolidColorBrush x:Key="WireBrightBrush" Color="#FF24433B"/>
        <SolidColorBrush x:Key="NeonGreenBrush" Color="#FF00E58B"/>
        <SolidColorBrush x:Key="NeonCyanBrush" Color="#FF00D4FF"/>
        <SolidColorBrush x:Key="TextMainBrush" Color="#FFE6F1EE"/>
        <SolidColorBrush x:Key="TextDimBrush" Color="#FF7A948C"/>
        <SolidColorBrush x:Key="TextCodeBrush" Color="#FFA8C7BE"/>

        <!-- Custom Ultra-Thin Dark Terminal ScrollBar (Zero White Windows Chrome) -->
        <Style TargetType="ScrollBar">
            <Setter Property="Width" Value="7"/>
            <Setter Property="MinWidth" Value="7"/>
            <Setter Property="Background" Value="#FF06090D"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ScrollBar">
                        <Border Background="{TemplateBinding Background}" CornerRadius="0">
                            <Track x:Name="PART_Track" IsDirectionReversed="True">
                                <Track.Thumb>
                                    <Thumb>
                                        <Thumb.Template>
                                            <ControlTemplate TargetType="Thumb">
                                                <Border Background="#FF1C352E" CornerRadius="2" Margin="1"/>
                                            </ControlTemplate>
                                        </Thumb.Template>
                                    </Thumb>
                                </Track.Thumb>
                            </Track>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="PanelStyle" TargetType="Border">
            <Setter Property="Background" Value="{StaticResource PanelBrush}"/>
            <Setter Property="BorderBrush" Value="{StaticResource WireBrush}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CornerRadius" Value="3"/>
        </Style>

        <Style TargetType="Button">
            <Setter Property="Foreground" Value="#FFD6ECE4"/>
            <Setter Property="Background" Value="#FF0D1419"/>
            <Setter Property="BorderBrush" Value="#FF1E362F"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="12,7"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="MinHeight" Value="33"/>
            <Setter Property="FontFamily" Value="Consolas, Microsoft YaHei UI"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="FontSize" Value="11.5"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="ButtonBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="3" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="{TemplateBinding VerticalContentAlignment}"
                                              RecognizesAccessKey="True"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="ButtonBorder" Property="BorderBrush" Value="#FF00E58B"/>
                                <Setter TargetName="ButtonBorder" Property="Background" Value="#FF11211D"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="ButtonBorder" Property="Background" Value="#FF0A1714"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="ButtonBorder" Property="BorderBrush" Value="#FF00D4FF"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="ButtonBorder" Property="Opacity" Value="0.4"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="AccentButton" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
            <Setter Property="Background" Value="#FF00E58B"/>
            <Setter Property="BorderBrush" Value="#FF4DFFBA"/>
            <Setter Property="Foreground" Value="#FF03140D"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="ButtonBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1" CornerRadius="3" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="{TemplateBinding VerticalContentAlignment}"
                                              RecognizesAccessKey="True"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="ButtonBorder" Property="Background" Value="#FF38FFAE"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="ButtonBorder" Property="Background" Value="#FF00B86E"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="ButtonBorder" Property="Opacity" Value="0.4"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="CmdLinkButton" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
            <Setter Property="Background" Value="#FF070C10"/>
            <Setter Property="BorderBrush" Value="#FF172824"/>
            <Setter Property="Foreground" Value="#FF8FB5A9"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="Padding" Value="9,6"/>
            <Setter Property="MinHeight" Value="28"/>
            <Setter Property="FontSize" Value="10.5"/>
        </Style>

        <Style x:Key="NavButton" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="BorderBrush" Value="Transparent"/>
            <Setter Property="Foreground" Value="#FF7A948C"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="Padding" Value="10,9"/>
            <Setter Property="MinHeight" Value="36"/>
        </Style>

        <Style x:Key="AccountButton" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
            <Setter Property="Background" Value="#FF090D12"/>
            <Setter Property="BorderBrush" Value="#FF182824"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
            <Setter Property="VerticalContentAlignment" Value="Stretch"/>
            <Setter Property="Padding" Value="0"/>
            <Setter Property="MinHeight" Value="100"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="CardBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="3">
                            <ContentPresenter HorizontalAlignment="Stretch" VerticalAlignment="Stretch"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="CardBorder" Property="BorderBrush" Value="#FF00E58B"/>
                                <Setter TargetName="CardBorder" Property="Background" Value="#FF0C1816"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="CardBorder" Property="Background" Value="#FF071210"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="CardBorder" Property="Opacity" Value="0.55"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ComboBox">
            <Setter Property="Background" Value="#FF060A0E"/>
            <Setter Property="Foreground" Value="#FF00E58B"/>
            <Setter Property="BorderBrush" Value="#FF1D352E"/>
            <Setter Property="Padding" Value="9,5"/>
            <Setter Property="FontFamily" Value="Consolas, Microsoft YaHei UI"/>
            <Setter Property="FontSize" Value="11.5"/>
            <Setter Property="SnapsToDevicePixels" Value="True"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBox">
                        <Grid>
                            <ToggleButton Focusable="False" ClickMode="Press"
                                          Background="{TemplateBinding Background}"
                                          BorderBrush="{TemplateBinding BorderBrush}"
                                          BorderThickness="1"
                                          IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}">
                                <ToggleButton.Template>
                                    <ControlTemplate TargetType="ToggleButton">
                                        <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="3">
                                            <Path HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,10,0" Data="M0,0 L4,4 L8,0" Stroke="#FF00E58B" StrokeThickness="1.4"/>
                                        </Border>
                                    </ControlTemplate>
                                </ToggleButton.Template>
                            </ToggleButton>
                            <ContentPresenter IsHitTestVisible="False" Margin="10,5,26,5" VerticalAlignment="Center" HorizontalAlignment="Left"
                                              Content="{TemplateBinding SelectionBoxItem}"
                                              ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                              ContentTemplateSelector="{TemplateBinding ItemTemplateSelector}"
                                              TextElement.Foreground="{TemplateBinding Foreground}"/>
                            <Popup Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}" AllowsTransparency="True" Focusable="False" PopupAnimation="Slide">
                                <Border Background="#FF070B10" BorderBrush="#FF00E58B" BorderThickness="1" CornerRadius="3" MinWidth="{Binding ActualWidth, RelativeSource={RelativeSource TemplatedParent}}" MaxHeight="260" Margin="0,2,0,0" Padding="2">
                                    <ScrollViewer><ItemsPresenter/></ScrollViewer>
                                </Border>
                            </Popup>
                        </Grid>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter Property="Background" Value="#FF070A0E"/>
                                <Setter Property="Foreground" Value="#FF4B635C"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ComboBoxItem">
            <Setter Property="Foreground" Value="#FFD6ECE4"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Padding" Value="9,6"/>
            <Setter Property="FontFamily" Value="Consolas, Microsoft YaHei UI"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBoxItem">
                        <Border Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}">
                            <ContentPresenter TextElement.Foreground="{TemplateBinding Foreground}"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsHighlighted" Value="True">
                                <Setter Property="Background" Value="#FF112520"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter Property="Background" Value="#2600E58B"/>
                                <Setter Property="Foreground" Value="#FF00FF9C"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="TextBox">
            <Setter Property="Background" Value="#FF060A0E"/>
            <Setter Property="Foreground" Value="#FF00FF9C"/>
            <Setter Property="BorderBrush" Value="#FF1D352E"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="9,5"/>
            <Setter Property="FontFamily" Value="Consolas, Microsoft YaHei UI"/>
            <Setter Property="FontSize" Value="11.5"/>
            <Setter Property="CaretBrush" Value="#FF00FF9C"/>
            <Setter Property="SelectionBrush" Value="#FF00E58B"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="TextBox">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="3" Padding="{TemplateBinding Padding}">
                            <ScrollViewer x:Name="PART_ContentHost" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsFocused" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#FF00E58B"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="PasswordBox">
            <Setter Property="Background" Value="#FF060A0E"/>
            <Setter Property="Foreground" Value="#FF00FF9C"/>
            <Setter Property="BorderBrush" Value="#FF1D352E"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="9,5"/>
            <Setter Property="FontFamily" Value="Consolas, Microsoft YaHei UI"/>
            <Setter Property="FontSize" Value="11.5"/>
            <Setter Property="CaretBrush" Value="#FF00FF9C"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="PasswordBox">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="3" Padding="{TemplateBinding Padding}">
                            <ScrollViewer x:Name="PART_ContentHost" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsFocused" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#FF00E58B"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="#FFD6ECE4"/>
            <Setter Property="FontFamily" Value="Consolas, Microsoft YaHei UI"/>
            <Setter Property="FontSize" Value="11.5"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                            <Border x:Name="Box" Width="16" Height="16" CornerRadius="2" Background="#FF060A0E" BorderBrush="#FF26473E" BorderThickness="1.2" Margin="0,0,8,0">
                                <Path x:Name="CheckMark" Data="M3,8 L6.5,11.5 L12.5,4.5" Stroke="#FF03140D" StrokeThickness="2" Visibility="Collapsed"/>
                            </Border>
                            <ContentPresenter VerticalAlignment="Center"/>
                        </StackPanel>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="Box" Property="Background" Value="#FF00E58B"/>
                                <Setter TargetName="Box" Property="BorderBrush" Value="#FF4DFFBA"/>
                                <Setter TargetName="CheckMark" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Box" Property="BorderBrush" Value="#FF00E58B"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
"@

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="WANHE://GUARD — Claude 防封安全终端 v1.10" Width="1200" Height="900" MinWidth="720" MinHeight="660" ResizeMode="CanResize"
        WindowStartupLocation="CenterScreen" Background="#FF05070A" Foreground="#FFE6F1EE" FontFamily="Consolas, Microsoft YaHei UI" UseLayoutRounding="True">
    <Window.Resources>
        $sharedStyles
        <Style TargetType="ListBoxItem">
            <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
            <Setter Property="Focusable" Value="False"/>
            <Setter Property="Padding" Value="0"/>
            <Setter Property="Margin" Value="0"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ListBoxItem">
                        <ContentPresenter/>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <Grid x:Name="MainLayout">
        <Grid.ColumnDefinitions><ColumnDefinition Width="228"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>

        <!-- LEFT TACTICAL TERMINAL RAIL -->
        <Border x:Name="Sidebar" Grid.Column="0" Background="{StaticResource RailBrush}" BorderBrush="{StaticResource WireBrush}" BorderThickness="0,0,1,0">
            <Grid Margin="14,18,14,16">
                <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>

                <!-- Terminal Brand Header -->
                <Border Grid.Row="0" Background="#FF090E13" BorderBrush="#FF1B332C" BorderThickness="1" CornerRadius="3" Padding="10,9" Margin="0,0,0,18">
                    <Grid>
                        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                        <Border Width="34" Height="34" CornerRadius="3" Background="#1A00E58B" BorderBrush="#FF00E58B" BorderThickness="1">
                            <TextBlock Text="&gt;_" FontFamily="Consolas" FontSize="15" FontWeight="Bold" Foreground="#FF00FF9C" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <StackPanel x:Name="BrandDescription" Grid.Column="1" Margin="10,0,0,0" VerticalAlignment="Center">
                            <TextBlock Text="WANHE://GUARD" FontFamily="Consolas" FontSize="13.5" FontWeight="Bold" Foreground="#FF00FF9C"/>
                            <TextBlock Text="ANTI-BAN KERNEL v1.10" FontFamily="Consolas" FontSize="9.5" Foreground="#FF638077" Margin="0,2,0,0"/>
                        </StackPanel>
                    </Grid>
                </Border>

                <!-- Command Navigation -->
                <StackPanel x:Name="NavigationPanel" Grid.Row="1">
                    <TextBlock Text="// COMMAND_MODULES" FontFamily="Consolas" FontSize="9.5" Foreground="#FF456159" Margin="6,0,0,7"/>
                    <Border Background="#1700E58B" BorderBrush="#FF00E58B" BorderThickness="2,0,0,0" CornerRadius="2" Padding="10,9" Margin="0,0,0,4">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock x:Name="ActiveNavLabel" Text="&gt; 01_安全控制台" FontFamily="Consolas, Microsoft YaHei UI" FontSize="12" FontWeight="Bold" Foreground="#FF00FF9C"/>
                            <TextBlock x:Name="ActiveNavCompactLabel" Text="01" FontFamily="Consolas" FontWeight="Bold" Foreground="#FF00FF9C" Visibility="Collapsed" HorizontalAlignment="Center"/>
                        </StackPanel>
                    </Border>
                    <Button x:Name="BtnTools" Style="{StaticResource NavButton}" HorizontalAlignment="Stretch" Margin="0,0,0,4" ToolTip="指纹体检、CLI 体检、隔离浏览器与加密快照">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock x:Name="NavToolsLabel" Text="  02_渗透工具箱" FontFamily="Consolas, Microsoft YaHei UI" FontSize="12"/>
                            <TextBlock x:Name="NavToolsCompactLabel" Text="02" FontFamily="Consolas" Visibility="Collapsed" HorizontalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                    <Button x:Name="BtnSettings" Style="{StaticResource NavButton}" HorizontalAlignment="Stretch" ToolTip="自定义非关键安检项与日志规则">
                        <StackPanel Orientation="Horizontal">
                            <TextBlock x:Name="NavSettingsLabel" Text="  03_审计规则集" FontFamily="Consolas, Microsoft YaHei UI" FontSize="12"/>
                            <TextBlock x:Name="NavSettingsCompactLabel" Text="03" FontFamily="Consolas" Visibility="Collapsed" HorizontalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                </StackPanel>

                <!-- Bottom Daemon & Network Ops -->
                <StackPanel Grid.Row="2" VerticalAlignment="Bottom">
                    <Border x:Name="GuardCard" Background="#FF070C10" BorderBrush="#FF1A332B" BorderThickness="1" CornerRadius="3" Padding="11,10" Margin="0,0,0,10">
                        <StackPanel>
                            <Grid>
                                <StackPanel Orientation="Horizontal">
                                    <Ellipse x:Name="GuardStatusDot" Width="7" Height="7" Fill="#FFFFB020" VerticalAlignment="Center" Margin="0,0,7,0"/>
                                    <TextBlock Text="KILL-SWITCH" FontFamily="Consolas" FontSize="11" FontWeight="Bold" Foreground="#FFE6F1EE"/>
                                </StackPanel>
                                <TextBlock Text="10s_LOOP" FontFamily="Consolas" FontSize="9.5" Foreground="#FF00E58B" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                            </Grid>
                            <TextBlock Text="断网/TUN 掉落秒级熔断受保护进程，阻断真实 IP 握手包。" FontFamily="Microsoft YaHei UI" FontSize="10" Foreground="#FF7A948C" TextWrapping="Wrap" Margin="0,6,0,0" LineHeight="15"/>
                        </StackPanel>
                    </Border>

                    <Border x:Name="WanheCard" Background="#FF070B0F" BorderBrush="#FF152421" BorderThickness="1" CornerRadius="3" Padding="10,9">
                        <StackPanel>
                            <TextBlock Text="// WANHE_NET_OPS" FontFamily="Consolas" FontSize="9.5" Foreground="#FF00D4FF" FontWeight="Bold"/>
                            <TextBlock Text="检出机房 ASN 或频繁跳 IP？" FontFamily="Microsoft YaHei UI" FontSize="10" Foreground="#FF7A948C" Margin="0,4,0,8"/>
                            <Button x:Name="BtnOpenWebCheck" Style="{StaticResource CmdLinkButton}" Content="$ open /network-check" Margin="0,0,0,5" ToolTip="打开 WANHE AI 免费 Cloudflare 测速与指纹体检"/>
                            <Button x:Name="BtnOpenNetworkEnv" Style="{StaticResource CmdLinkButton}" Content="$ open /static-ip-router" ToolTip="查看独享静态家宽与预调软路由防封方案"/>
                        </StackPanel>
                    </Border>
                </StackPanel>
            </Grid>
        </Border>

        <!-- RIGHT MAIN CONSOLE AREA -->
        <Grid Grid.Column="1">
            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>

            <!-- Top Live Telemetry Strip -->
            <Border Grid.Row="0" Background="#FF070A0F" BorderBrush="{StaticResource WireBrush}" BorderThickness="0,0,0,1" Padding="22,8">
                <Grid>
                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <TextBlock Text="root@wanhe-guard:~#" FontFamily="Consolas" FontSize="11" FontWeight="Bold" Foreground="#FF00FF9C"/>
                        <TextBlock Text=" ./audit --fail-closed --probes=18 --stun=rfc5389" FontFamily="Consolas" FontSize="11" Foreground="#FF7A948C"/>
                    </StackPanel>
                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                        <TextBlock Text="ACTIVE_VAULT=[" FontFamily="Consolas" FontSize="10.5" Foreground="#FF5A756D"/>
                        <TextBlock x:Name="CurrentAccount" Text="NONE" FontFamily="Consolas" FontSize="10.5" FontWeight="Bold" Foreground="#FF00D4FF"/>
                        <TextBlock Text="]" FontFamily="Consolas" FontSize="10.5" Foreground="#FF5A756D"/>
                    </StackPanel>
                </Grid>
            </Border>

            <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                <StackPanel Margin="22,16,22,18">

                    <!-- Command Header -->
                    <Grid x:Name="HeaderGrid" Margin="0,0,0,14">
                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                        <StackPanel x:Name="HeaderTitle" VerticalAlignment="Center" Margin="0,0,16,0">
                            <TextBlock Text="[00] FAIL-CLOSED ENVIRONMENT &amp; VAULT CONTROLLER" FontFamily="Consolas" FontSize="10" Foreground="#FF00D4FF"/>
                            <TextBlock Text="Claude 防封安全审计与隔离终端" FontFamily="Microsoft YaHei UI" FontSize="20" FontWeight="Bold" Foreground="#FFF1FAF7" Margin="0,3,0,0"/>
                        </StackPanel>
                        <StackPanel x:Name="HeaderActions" Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                            <Button x:Name="BtnRefresh" Content="↻ ./recheck 重新安检" Margin="0,0,9,0" ToolTip="立即执行 18 项系统级环境安全审计"/>
                            <Button x:Name="BtnFix" Content="⚡ ./autofix 一键修复" Style="{StaticResource AccentButton}" ToolTip="自动修复时区、IPv6、DNS 缓存并启用断网急停保镖（需管理员授权）"/>
                        </StackPanel>
                    </Grid>

                    <!-- First-Run Callout -->
                    <Border x:Name="FirstRunNotice" Visibility="Collapsed" Background="#1AFFB020" BorderBrush="#FFFFB020" BorderThickness="1" CornerRadius="3" Margin="0,0,0,12" Padding="12,9">
                        <TextBlock x:Name="FirstRunText" Foreground="#FFFFE2A8" FontFamily="Consolas, Microsoft YaHei UI" FontSize="11.5" TextWrapping="Wrap"/>
                    </Border>

                    <!-- HERO ROW: POSTURE TELEMETRY + TUN ENGINE -->
                    <Grid x:Name="HeroGrid" Margin="0,0,0,14">
                        <Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="12"/><ColumnDefinition Width="2*"/></Grid.ColumnDefinitions>

                        <!-- Posture Telemetry Panel -->
                        <Border x:Name="StatusCard" Grid.Column="0" Style="{StaticResource PanelStyle}" Padding="16,13">
                            <Grid>
                                <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                                <Grid Grid.Row="0">
                                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                                    <Border x:Name="StatusIconBorder" Width="40" Height="40" CornerRadius="3" Background="#1AFFB020" BorderBrush="#55FFB020" BorderThickness="1" VerticalAlignment="Center" Margin="0,0,13,0">
                                        <TextBlock x:Name="StatusIcon" Text="…" Foreground="#FFFFB020" FontFamily="Consolas" FontSize="20" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                    </Border>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="0,0,10,0">
                                        <TextBlock Text="[01] SECURITY_POSTURE // 实时环境评级" FontFamily="Consolas, Microsoft YaHei UI" FontSize="13.5" FontWeight="Bold" Foreground="#FFE6F1EE"/>
                                        <TextBlock Text="BLOCK-ON-FAIL 硬性拦截 · 任一关键防泄漏项未过禁止拉起" FontFamily="Microsoft YaHei UI" FontSize="10.5" Foreground="#FF7A948C" Margin="0,3,0,0"/>
                                    </StackPanel>
                                    <Border x:Name="StatusPill" Grid.Column="2" VerticalAlignment="Center" Padding="10,4" CornerRadius="2" Background="#22FFB020" BorderBrush="#66FFB020" BorderThickness="1">
                                        <TextBlock x:Name="StatusText" Text="SCANNING" FontFamily="Consolas, Microsoft YaHei UI" FontSize="11" FontWeight="Bold" Foreground="#FFFFB020"/>
                                    </Border>
                                </Grid>
                                <UniformGrid Grid.Row="1" Columns="4" Margin="0,12,0,0">
                                    <Border Background="#FF05080B" BorderBrush="#FF142A23" BorderThickness="1" CornerRadius="2" Padding="10,6" Margin="0,0,6,0">
                                        <DockPanel>
                                            <TextBlock Text="PASS" FontFamily="Consolas" FontSize="10" Foreground="#FF5E8A7B" VerticalAlignment="Center"/>
                                            <TextBlock x:Name="CountPass" Text="00" FontFamily="Consolas" FontSize="16" FontWeight="Bold" Foreground="#FF00FF9C" HorizontalAlignment="Right"/>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#FF05080B" BorderBrush="#FF2C2314" BorderThickness="1" CornerRadius="2" Padding="10,6" Margin="2,0,4,0">
                                        <DockPanel>
                                            <TextBlock Text="WARN" FontFamily="Consolas" FontSize="10" Foreground="#FF997B3D" VerticalAlignment="Center"/>
                                            <TextBlock x:Name="CountWarn" Text="00" FontFamily="Consolas" FontSize="16" FontWeight="Bold" Foreground="#FFFFB020" HorizontalAlignment="Right"/>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#FF05080B" BorderBrush="#FF30161D" BorderThickness="1" CornerRadius="2" Padding="10,6" Margin="4,0,2,0">
                                        <DockPanel>
                                            <TextBlock Text="FAIL" FontFamily="Consolas" FontSize="10" Foreground="#FF994D5C" VerticalAlignment="Center"/>
                                            <TextBlock x:Name="CountFail" Text="00" FontFamily="Consolas" FontSize="16" FontWeight="Bold" Foreground="#FFFF3B5C" HorizontalAlignment="Right"/>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#FF05080B" BorderBrush="#FF1A242B" BorderThickness="1" CornerRadius="2" Padding="10,6" Margin="6,0,0,0">
                                        <DockPanel>
                                            <TextBlock Text="SKIP" FontFamily="Consolas" FontSize="10" Foreground="#FF5E737D" VerticalAlignment="Center"/>
                                            <TextBlock x:Name="CountSkip" Text="00" FontFamily="Consolas" FontSize="16" FontWeight="Bold" Foreground="#FF7A94A3" HorizontalAlignment="Right"/>
                                        </DockPanel>
                                    </Border>
                                </UniformGrid>
                            </Grid>
                        </Border>

                        <!-- TUN & Proxy Selector Panel -->
                        <Border x:Name="ProxyCard" Grid.Column="2" Style="{StaticResource PanelStyle}" Padding="15,12">
                            <StackPanel VerticalAlignment="Center">
                                <DockPanel>
                                    <TextBlock Text="[02] TUN_ENGINE // 代理内核" FontFamily="Consolas, Microsoft YaHei UI" FontSize="11.5" FontWeight="Bold" Foreground="#FFE6F1EE"/>
                                    <TextBlock Text="AUTO-REAUDIT" FontFamily="Consolas" FontSize="9.5" Foreground="#FF00E58B" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                                </DockPanel>
                                <Grid Margin="0,9,0,0">
                                    <Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="8"/><ColumnDefinition Width="2*"/></Grid.ColumnDefinitions>
                                    <StackPanel Grid.Column="0">
                                        <TextBlock Text="CLIENT_MODE" FontFamily="Consolas" FontSize="9.5" Foreground="#FF638077" Margin="0,0,0,4"/>
                                        <ComboBox x:Name="ProxyClient" MinHeight="32" IsEnabled="False" ToolTip="选择当前运行的代理内核">
                                            <ComboBoxItem Content="Clash Verge" Tag="clash-verge"/><ComboBoxItem Content="FlClash" Tag="flclash"/>
                                            <ComboBoxItem Content="sing-box" Tag="sing-box"/><ComboBoxItem Content="ClashX" Tag="clashx"/>
                                            <ComboBoxItem Content="Surge" Tag="surge"/><ComboBoxItem Content="WireGuard" Tag="wireguard"/>
                                            <ComboBoxItem Content="Other TUN" Tag="other"/><ComboBoxItem Content="Auto Detect" Tag="auto"/>
                                        </ComboBox>
                                    </StackPanel>
                                    <StackPanel Grid.Column="2">
                                        <TextBlock Text="FLCLASH_PORT" FontFamily="Consolas" FontSize="9.5" Foreground="#FF638077" Margin="0,0,0,4"/>
                                        <TextBox x:Name="FlClashPort" MinHeight="32" ToolTip="留空自动探测；可填 9090 或 127.0.0.1:9090"/>
                                    </StackPanel>
                                </Grid>
                                <TextBlock Text=":: 变更代理模式后立即触发全量 18 项复检" FontFamily="Consolas, Microsoft YaHei UI" FontSize="9.5" Foreground="#FF546E66" Margin="0,8,0,0"/>
                            </StackPanel>
                        </Border>
                    </Grid>

                    <!-- ISOLATED VAULTS ROW (A / B / C / D) -->
                    <DockPanel Margin="0,0,0,8">
                        <TextBlock Text="[03] SESSION_VAULTS // 物理快照隔离槽位" FontFamily="Consolas, Microsoft YaHei UI" FontSize="12.5" FontWeight="Bold" Foreground="#FFE6F1EE"/>
                        <TextBlock Text="ATOMIC_SWAP · 独立设备指纹与凭据卷 · 切换前强制复检" FontFamily="Consolas, Microsoft YaHei UI" FontSize="10" Foreground="#FF5E7A72" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                    </DockPanel>
                    <Grid x:Name="AccountGrid" Margin="0,0,0,12">
                        <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
                        <Button x:Name="BtnA" Grid.Column="0" Style="{StaticResource AccountButton}" Margin="0,0,9,4" IsEnabled="False" ToolTip="切换或初始化独立隔离槽位 A">
                            <Grid>
                                <Grid.RowDefinitions><RowDefinition Height="3"/><RowDefinition Height="*"/></Grid.RowDefinitions>
                                <Border x:Name="TopBarA" Grid.Row="0" Background="#FF1E362F"/>
                                <StackPanel Grid.Row="1" Margin="13,10,13,11">
                                    <DockPanel>
                                        <Border x:Name="BadgeBgA" Background="#FF12211D" BorderBrush="#FF1F3D35" BorderThickness="1" CornerRadius="2" Padding="7,2">
                                            <TextBlock x:Name="BadgeTxtA" Text="VAULT::0xA" FontFamily="Consolas" FontSize="10.5" FontWeight="Bold" Foreground="#FF9BB8AF"/>
                                        </Border>
                                        <Border x:Name="StatePillA" HorizontalAlignment="Right" VerticalAlignment="Center" CornerRadius="2" Padding="6,2" Background="#FF11191F">
                                            <TextBlock x:Name="StateTextA" Text="[EMPTY]" FontFamily="Consolas" FontSize="9.5" FontWeight="Bold" Foreground="#FF638077"/>
                                        </Border>
                                    </DockPanel>
                                    <TextBlock Text="独立环境槽位 A" FontFamily="Microsoft YaHei UI" FontSize="13.5" FontWeight="Bold" Foreground="#FFF1FAF7" Margin="0,10,0,0"/>
                                    <TextBlock x:Name="AccountASubtitle" Text="uninitialized" FontFamily="Consolas, Microsoft YaHei UI" FontSize="10" Foreground="#FF6D877F" TextWrapping="Wrap" Margin="0,4,0,0"/>
                                </StackPanel>
                            </Grid>
                        </Button>
                        <Button x:Name="BtnB" Grid.Column="1" Style="{StaticResource AccountButton}" Margin="0,0,9,4" IsEnabled="False" ToolTip="切换或初始化独立隔离槽位 B">
                            <Grid>
                                <Grid.RowDefinitions><RowDefinition Height="3"/><RowDefinition Height="*"/></Grid.RowDefinitions>
                                <Border x:Name="TopBarB" Grid.Row="0" Background="#FF1E362F"/>
                                <StackPanel Grid.Row="1" Margin="13,10,13,11">
                                    <DockPanel>
                                        <Border x:Name="BadgeBgB" Background="#FF12211D" BorderBrush="#FF1F3D35" BorderThickness="1" CornerRadius="2" Padding="7,2">
                                            <TextBlock x:Name="BadgeTxtB" Text="VAULT::0xB" FontFamily="Consolas" FontSize="10.5" FontWeight="Bold" Foreground="#FF9BB8AF"/>
                                        </Border>
                                        <Border x:Name="StatePillB" HorizontalAlignment="Right" VerticalAlignment="Center" CornerRadius="2" Padding="6,2" Background="#FF11191F">
                                            <TextBlock x:Name="StateTextB" Text="[EMPTY]" FontFamily="Consolas" FontSize="9.5" FontWeight="Bold" Foreground="#FF638077"/>
                                        </Border>
                                    </DockPanel>
                                    <TextBlock Text="独立环境槽位 B" FontFamily="Microsoft YaHei UI" FontSize="13.5" FontWeight="Bold" Foreground="#FFF1FAF7" Margin="0,10,0,0"/>
                                    <TextBlock x:Name="AccountBSubtitle" Text="uninitialized" FontFamily="Consolas, Microsoft YaHei UI" FontSize="10" Foreground="#FF6D877F" TextWrapping="Wrap" Margin="0,4,0,0"/>
                                </StackPanel>
                            </Grid>
                        </Button>
                        <Button x:Name="BtnC" Grid.Column="2" Style="{StaticResource AccountButton}" Margin="0,0,9,4" IsEnabled="False" ToolTip="切换或初始化独立隔离槽位 C">
                            <Grid>
                                <Grid.RowDefinitions><RowDefinition Height="3"/><RowDefinition Height="*"/></Grid.RowDefinitions>
                                <Border x:Name="TopBarC" Grid.Row="0" Background="#FF1E362F"/>
                                <StackPanel Grid.Row="1" Margin="13,10,13,11">
                                    <DockPanel>
                                        <Border x:Name="BadgeBgC" Background="#FF12211D" BorderBrush="#FF1F3D35" BorderThickness="1" CornerRadius="2" Padding="7,2">
                                            <TextBlock x:Name="BadgeTxtC" Text="VAULT::0xC" FontFamily="Consolas" FontSize="10.5" FontWeight="Bold" Foreground="#FF9BB8AF"/>
                                        </Border>
                                        <Border x:Name="StatePillC" HorizontalAlignment="Right" VerticalAlignment="Center" CornerRadius="2" Padding="6,2" Background="#FF11191F">
                                            <TextBlock x:Name="StateTextC" Text="[EMPTY]" FontFamily="Consolas" FontSize="9.5" FontWeight="Bold" Foreground="#FF638077"/>
                                        </Border>
                                    </DockPanel>
                                    <TextBlock Text="独立环境槽位 C" FontFamily="Microsoft YaHei UI" FontSize="13.5" FontWeight="Bold" Foreground="#FFF1FAF7" Margin="0,10,0,0"/>
                                    <TextBlock x:Name="AccountCSubtitle" Text="uninitialized" FontFamily="Consolas, Microsoft YaHei UI" FontSize="10" Foreground="#FF6D877F" TextWrapping="Wrap" Margin="0,4,0,0"/>
                                </StackPanel>
                            </Grid>
                        </Button>
                        <Button x:Name="BtnD" Grid.Column="3" Style="{StaticResource AccountButton}" Margin="0,0,0,4" IsEnabled="False" ToolTip="切换或初始化独立隔离槽位 D">
                            <Grid>
                                <Grid.RowDefinitions><RowDefinition Height="3"/><RowDefinition Height="*"/></Grid.RowDefinitions>
                                <Border x:Name="TopBarD" Grid.Row="0" Background="#FF1E362F"/>
                                <StackPanel Grid.Row="1" Margin="13,10,13,11">
                                    <DockPanel>
                                        <Border x:Name="BadgeBgD" Background="#FF12211D" BorderBrush="#FF1F3D35" BorderThickness="1" CornerRadius="2" Padding="7,2">
                                            <TextBlock x:Name="BadgeTxtD" Text="VAULT::0xD" FontFamily="Consolas" FontSize="10.5" FontWeight="Bold" Foreground="#FF9BB8AF"/>
                                        </Border>
                                        <Border x:Name="StatePillD" HorizontalAlignment="Right" VerticalAlignment="Center" CornerRadius="2" Padding="6,2" Background="#FF11191F">
                                            <TextBlock x:Name="StateTextD" Text="[EMPTY]" FontFamily="Consolas" FontSize="9.5" FontWeight="Bold" Foreground="#FF638077"/>
                                        </Border>
                                    </DockPanel>
                                    <TextBlock Text="独立环境槽位 D" FontFamily="Microsoft YaHei UI" FontSize="13.5" FontWeight="Bold" Foreground="#FFF1FAF7" Margin="0,10,0,0"/>
                                    <TextBlock x:Name="AccountDSubtitle" Text="uninitialized" FontFamily="Consolas, Microsoft YaHei UI" FontSize="10" Foreground="#FF6D877F" TextWrapping="Wrap" Margin="0,4,0,0"/>
                                </StackPanel>
                            </Grid>
                        </Button>
                    </Grid>

                    <!-- BOTTOM OPS MATRIX: 2-COLUMN 18-PROBE AUDIT + LIVE STDOUT CONSOLE -->
                    <Grid x:Name="BottomGrid">
                        <Grid.ColumnDefinitions><ColumnDefinition Width="13*"/><ColumnDefinition Width="12"/><ColumnDefinition Width="7*"/></Grid.ColumnDefinitions>

                        <!-- Left: ALL 18 PROBES VISIBLE AT ONCE IN 2-COLUMN HEX TERMINAL GRID -->
                        <Border Grid.Column="0" Style="{StaticResource PanelStyle}" Padding="14,12">
                            <StackPanel>
                                <DockPanel Margin="0,0,0,9">
                                    <TextBlock Text="[04] AUDIT_MATRIX // 18 项系统级防封探针" FontFamily="Consolas, Microsoft YaHei UI" FontSize="12.5" FontWeight="Bold" Foreground="#FFE6F1EE"/>
                                    <TextBlock Text="HEX 0x01–0x12 · ALL PROBES LIVE" FontFamily="Consolas" FontSize="9.5" Foreground="#FF00E58B" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                                </DockPanel>
                                <ListBox x:Name="CheckList" Background="Transparent" BorderThickness="0" Foreground="#FFE6F1EE" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
                                    <ListBox.ItemsPanel>
                                        <ItemsPanelTemplate>
                                            <UniformGrid Columns="2"/>
                                        </ItemsPanelTemplate>
                                    </ListBox.ItemsPanel>
                                    <ListBox.ItemTemplate>
                                        <DataTemplate>
                                            <Border Background="#FF06090D" BorderBrush="#FF142320" BorderThickness="1" CornerRadius="2" Padding="8,4.5" Margin="0,0,6,4" ToolTip="{Binding Detail}">
                                                <Grid>
                                                    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                                                    <Grid Grid.Row="0">
                                                        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                                                        <TextBlock Grid.Column="0" Text="{Binding Code}" FontFamily="Consolas" FontSize="10" Foreground="#FF4D7268" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                                        <TextBlock Grid.Column="1" Text="{Binding Name}" FontFamily="Microsoft YaHei UI" FontSize="11.5" FontWeight="SemiBold" Foreground="#FFE6F1EE" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                                                        <Border Grid.Column="2" Background="{Binding PillBg}" BorderBrush="{Binding PillBorder}" BorderThickness="1" CornerRadius="2" Padding="5,1" Margin="6,0,0,0">
                                                            <TextBlock Text="{Binding StateTag}" FontFamily="Consolas" FontSize="9.5" FontWeight="Bold" Foreground="{Binding Color}"/>
                                                        </Border>
                                                    </Grid>
                                                    <TextBlock Grid.Row="1" Text="{Binding Detail}" FontFamily="Consolas, Microsoft YaHei UI" FontSize="9.5" Foreground="#FF6D877F" TextTrimming="CharacterEllipsis" Margin="0,3,0,0"/>
                                                </Grid>
                                            </Border>
                                        </DataTemplate>
                                    </ListBox.ItemTemplate>
                                </ListBox>
                            </StackPanel>
                        </Border>

                        <!-- Right: STDOUT Live Kernel Trace + Quick Ops Console -->
                        <StackPanel x:Name="BottomSidePanel" Grid.Column="2">
                            <Border Style="{StaticResource PanelStyle}" Padding="14,12" Margin="0,0,0,12">
                                <StackPanel>
                                    <DockPanel>
                                        <TextBlock Text="[05] STDOUT // 实时审计终端" FontFamily="Consolas, Microsoft YaHei UI" FontSize="12" FontWeight="Bold" Foreground="#FFE6F1EE"/>
                                        <TextBlock Text="LOCAL_TTY" FontFamily="Consolas" FontSize="9.5" Foreground="#FF00D4FF" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                                    </DockPanel>
                                    <Border Background="{StaticResource ConsoleBrush}" BorderBrush="#FF152823" BorderThickness="1" CornerRadius="2" Padding="11,9" Margin="0,9,0,0" MinHeight="120">
                                        <StackPanel>
                                            <TextBlock x:Name="ConsoleMeta" Text="[SYS] kernel=1.10.0 | fail-closed | local-only" FontFamily="Consolas" FontSize="9.5" Foreground="#FF45665D"/>
                                            <TextBlock x:Name="Banner" Text="&gt; ready. awaiting security probe execution..." FontFamily="Consolas, Microsoft YaHei UI" FontSize="11" Foreground="#FF00FF9C" TextWrapping="Wrap" Margin="0,7,0,0" LineHeight="17"/>
                                        </StackPanel>
                                    </Border>
                                    <Border x:Name="UpdateBar" Visibility="Collapsed" CornerRadius="2" Background="#1A00D4FF" BorderBrush="#FF00D4FF" BorderThickness="1" Padding="10" Margin="0,9,0,0">
                                        <StackPanel>
                                            <TextBlock x:Name="UpdateText" Text="" FontFamily="Consolas, Microsoft YaHei UI" FontSize="10.5" Foreground="#FFCFFAFE" TextWrapping="Wrap"/>
                                            <StackPanel Orientation="Horizontal" Margin="0,8,0,0">
                                                <Button x:Name="BtnUpdate" Content="升级核心" Padding="9,4" Margin="0,0,6,0" FontSize="10.5" Style="{StaticResource AccentButton}"/>
                                                <Button x:Name="BtnLater" Content="忽略" Padding="9,4" FontSize="10.5"/>
                                            </StackPanel>
                                        </StackPanel>
                                    </Border>
                                </StackPanel>
                            </Border>

                            <Border Style="{StaticResource PanelStyle}" Padding="14,12">
                                <StackPanel>
                                    <TextBlock Text="[06] TOOLKIT // 高级维护命令" FontFamily="Consolas, Microsoft YaHei UI" FontSize="12" FontWeight="Bold" Foreground="#FFE6F1EE"/>
                                    <TextBlock Text=":: fingerprint / cli-info / open-safe / snapshot" FontFamily="Consolas" FontSize="9.5" Foreground="#FF58756C" Margin="0,4,0,10"/>
                                    <StackPanel>
                                        <TextBlock Text="&gt; 设备指纹与 Claude Code CLI 只读深度体检" FontFamily="Microsoft YaHei UI" FontSize="10.5" Foreground="#FFA8C7BE"/>
                                        <TextBlock Text="&gt; 一次性无痕隔离浏览器（关窗即销毁卷）" FontFamily="Microsoft YaHei UI" FontSize="10.5" Foreground="#FFA8C7BE" Margin="0,5,0,0"/>
                                        <TextBlock Text="&gt; 出口国家自适应 + .csnap 加密快照迁移" FontFamily="Microsoft YaHei UI" FontSize="10.5" Foreground="#FFA8C7BE" Margin="0,5,0,11"/>
                                    </StackPanel>
                                    <Button x:Name="BtnOpenToolsCard" Content="$ ./launch --toolkit 打开渗透工具箱" HorizontalAlignment="Stretch"/>
                                </StackPanel>
                            </Border>
                        </StackPanel>
                    </Grid>

                    <!-- Terminal Footer Bar -->
                    <Grid Margin="0,12,0,0">
                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                            <Button x:Name="BtnDiagnostics" Content="$ export-diag 导出脱敏日志" Padding="10,5" FontSize="10.5" MinHeight="29" ToolTip="仅导出脱敏日志与状态，不包含任何凭据"/>
                            <TextBlock Text="  // ZERO TELEMETRY · ALL CHECKS RUN LOCALLY" FontFamily="Consolas" FontSize="9.5" Foreground="#FF456159" VerticalAlignment="Center"/>
                        </StackPanel>
                        <Button x:Name="BtnCheckUpdate" Grid.Column="1" Content="$ check-update" Padding="10,5" FontSize="10.5" MinHeight="29"/>
                    </Grid>
                </StackPanel>
            </ScrollViewer>
        </Grid>
    </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$win = [Windows.Markup.XamlReader]::Load($reader)
$rows = New-Object System.Collections.ObjectModel.ObservableCollection[Object]
$win.FindName('CheckList').ItemsSource = $rows
$checkNames = @('代理内核','TUN网卡','出口IP','IP一致','时区','地区','IPv6','DNS','WebRTC','保镖','规则置顶','客户端语言','ASN属性','生态可达性','IP纯净度','IP代理标记','IP机房属性','IP黑名单')
$clientModes = @('clash-verge','flclash','sing-box','clashx','surge','wireguard','other','auto')
$script:isBusy = $false
$script:environmentReady = $false
$script:currentClient = ''
$script:currentAccount = 'none'
$script:archivedAccounts = @()
$script:suppressClientEvent = $false
$script:suppressPortEvent = $false
$script:portLoaded = $false
$script:uiJob = $null
$script:uiTimer = $null
$script:uiOperation = ''
$script:activeToolOutput = $null

function New-Brush([string]$hex) {
    return (New-Object System.Windows.Media.BrushConverter).ConvertFromString($hex)
}

function Set-Status($text, $color) {
    $win.FindName('StatusText').Text = $text
    $win.FindName('StatusText').Foreground = New-Object System.Windows.Media.SolidColorBrush $color
    if ($color.G -gt $color.R -and $color.G -ge $color.B) {
        $icon = '✓'; $fg = '#FF00FF9C'; $bg = '#1A00E58B'; $bd = '#6600E58B'
    } elseif ($color.R -gt 0xC8 -and $color.G -ge 0x64 -and $color.G -lt 0xC8 -and $color.B -lt 0x64) {
        $icon = '…'; $fg = '#FFFFB020'; $bg = '#1AFFB020'; $bd = '#66FFB020'
    } elseif ($color.R -gt $color.G -and $color.R -gt $color.B) {
        $icon = '!'; $fg = '#FFFF3B5C'; $bg = '#1AFF3B5C'; $bd = '#66FF3B5C'
    } else {
        $icon = '…'; $fg = '#FF00D4FF'; $bg = '#1A00D4FF'; $bd = '#6600D4FF'
    }
    $win.FindName('StatusIcon').Text = $icon
    $win.FindName('StatusIcon').Foreground = New-Brush $fg
    $win.FindName('StatusIconBorder').Background = New-Brush $bg
    $win.FindName('StatusIconBorder').BorderBrush = New-Brush $bd
    $win.FindName('StatusPill').Background = New-Brush $bg
    $win.FindName('StatusPill').BorderBrush = New-Brush $bd
    $win.FindName('GuardStatusDot').Fill = New-Brush $fg
}
function Set-Banner([string]$text, [string]$kind = 'info') {
    $colors = @{ info = '#FF00D4FF'; success = '#FF00FF9C'; warn = '#FFFFB020'; error = '#FFFF3B5C' }
    $tags = @{ info = 'INFO'; success = 'PASS'; warn = 'WARN'; error = 'BLOCK' }
    $ts = (Get-Date).ToString('HH:mm:ss')
    $win.FindName('Banner').Text = "[$ts][$($tags[$kind])] > $text"
    $win.FindName('Banner').Foreground = New-Brush $colors[$kind]
}
function Set-Busy([bool]$busy) {
    $script:isBusy = $busy
    foreach ($name in @('BtnFix','BtnRefresh','BtnTools','BtnOpenToolsCard','BtnSettings','BtnDiagnostics')) { $win.FindName($name).IsEnabled = -not $busy }
    foreach ($name in @('BtnA','BtnB','BtnC','BtnD')) { $win.FindName($name).IsEnabled = (-not $busy -and $script:environmentReady) }
    $win.FindName('ProxyClient').IsEnabled = (-not $busy -and [bool]$script:currentClient)
    $win.FindName('FlClashPort').IsEnabled = -not $busy
    $win.FindName('BtnCheckUpdate').IsEnabled = (-not $busy -and -not $script:updateRunning)
}
function Invoke-Core([string[]]$coreArgs) {
    $script:lastCoreExit = 1
    if ($PSVersionTable.PSVersion.Major -ge 7) { $PSNativeCommandArgumentPassing = 'Legacy' }
    $quotedArgs = @($coreArgs | ForEach-Object { Quote-UiArgument ([string]$_) })
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $CORE @quotedArgs 2>$null
    $script:lastCoreExit = $LASTEXITCODE
    return ($out | Out-String).Trim()
}
function Quote-UiArgument([string]$Argument) {
    if ($Argument.Length -eq 0) { return '""' }
    if ($Argument -notmatch '[\s"]') { return $Argument }
    $result = New-Object System.Text.StringBuilder
    [void]$result.Append('"'); $slashes = 0
    foreach ($char in $Argument.ToCharArray()) {
        if ($char -eq [char]92) { $slashes++; continue }
        if ($char -eq '"') { [void]$result.Append(('\' * ($slashes * 2 + 1))); [void]$result.Append('"'); $slashes = 0; continue }
        if ($slashes) { [void]$result.Append(('\' * $slashes)); $slashes = 0 }
        [void]$result.Append($char)
    }
    [void]$result.Append(('\' * ($slashes * 2))); [void]$result.Append('"')
    return $result.ToString()
}
function Start-UiOperation([string]$Operation, [scriptblock]$Work, [object[]]$Arguments = @()) {
    if ($script:isBusy) { return $false }
    Set-Busy $true
    $script:uiOperation = $Operation
    try { $script:uiJob = Start-Job -ScriptBlock $Work -ArgumentList $Arguments } catch {
        Set-Busy $false; Set-Banner "无法启动后台任务：$($_.Exception.Message)" 'error'; return $false
    }
    $script:uiTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:uiTimer.Interval = [TimeSpan]::FromMilliseconds(400)
    $script:uiTimer.Add_Tick({
        if (-not $script:uiJob) { $script:uiTimer.Stop(); return }
        $state = $script:uiJob.State
        if ($state -notin @('Completed','Failed','Stopped')) { return }
        $script:uiTimer.Stop()
        $result = Receive-Job $script:uiJob -ErrorAction SilentlyContinue | Select-Object -Last 1
        Remove-Job $script:uiJob -Force -ErrorAction SilentlyContinue
        $script:uiJob = $null
        $operation = $script:uiOperation
        Set-Busy $false
        Complete-UiOperation $operation $result
    })
    $script:uiTimer.Start()
    return $true
}
function Start-CommandOperation([string]$Operation, [string[]]$CoreArgs, [string]$Secret = $null) {
    $work = {
        param($core, [string[]]$commandArgs, [string]$inputText)
        try {
            $allArgs = @('-NoProfile','-ExecutionPolicy','Bypass','-File',$core) + $commandArgs
            $quoted = @($allArgs | ForEach-Object {
                $arg = [string]$_
                if ($arg -notmatch '[\s"]') { $arg } else {
                    $sb = New-Object System.Text.StringBuilder; [void]$sb.Append('"'); $slashes = 0
                    foreach ($char in $arg.ToCharArray()) {
                        if ($char -eq [char]92) { $slashes++; continue }
                        if ($char -eq '"') { [void]$sb.Append(('\' * ($slashes * 2 + 1))); [void]$sb.Append('"'); $slashes = 0; continue }
                        if ($slashes) { [void]$sb.Append(('\' * $slashes)); $slashes = 0 }
                        [void]$sb.Append($char)
                    }
                    [void]$sb.Append(('\' * ($slashes * 2))); [void]$sb.Append('"'); $sb.ToString()
                }
            })
            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = 'powershell.exe'; $psi.Arguments = $quoted -join ' '
            $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
            $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
            $psi.StandardOutputEncoding = [Text.Encoding]::UTF8; $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
            if ($null -ne $inputText) { $psi.RedirectStandardInput = $true }
            $process = [System.Diagnostics.Process]::Start($psi)
            if ($null -ne $inputText) { $process.StandardInput.WriteLine($inputText); $process.StandardInput.Close() }
            $stdout = $process.StandardOutput.ReadToEndAsync()
            $stderr = $process.StandardError.ReadToEndAsync()
            if (-not $process.WaitForExit(900000)) {
                try { $process.Kill() } catch {}
                return [pscustomobject]@{ Text = '操作超时，请重试'; Exit = 1 }
            }
            $text = ($stdout.GetAwaiter().GetResult() + $stderr.GetAwaiter().GetResult()).Trim()
            [pscustomobject]@{ Text = $text; Exit = $process.ExitCode }
        } catch { [pscustomobject]@{ Text = $_.Exception.Message; Exit = 1 } }
    }
    Start-UiOperation $Operation $work @($CORE, $CoreArgs, $Secret)
}
function Apply-ClientOutput([string]$Text) {
    $mode = ''
    foreach ($line in ($Text -split "`r?`n")) { if ($line -match '^client=([a-z-]+)$') { $mode = $Matches[1] } }
    if ($clientModes -notcontains $mode) { $script:currentClient = ''; return $false }
    $script:currentClient = $mode
    $script:suppressClientEvent = $true
    foreach ($item in $win.FindName('ProxyClient').Items) { if ([string]$item.Tag -eq $mode) { $win.FindName('ProxyClient').SelectedItem = $item; break } }
    $script:suppressClientEvent = $false
    return $true
}
function Apply-FlClashPort([string]$Text) {
    $value = ''
    foreach ($line in ($Text -split "`r?`n")) { if ($line -match '^port=(.*)$') { $value = $Matches[1] } }
    if ($value -eq 'auto') { $value = '' }
    $script:savedFlClashPort = if ($value) { $value } else { 'auto' }
    $box = $win.FindName('FlClashPort')
    if (-not $box) { return }
    $script:suppressPortEvent = $true
    $box.Text = $value
    $script:suppressPortEvent = $false
    $script:portLoaded = $true
}
function Apply-StatusOutput([string]$Text) {
    $fields = @{}
    foreach ($token in ($Text -split '\s+')) {
        $pair = $token -split '=', 2
        if ($pair.Count -eq 2) { $fields[$pair[0]] = $pair[1] }
    }
    $current = [string]$fields['current']
    if ($current -notin @('A','B','C','D','none')) { return $false }
    $archived = @()
    if ($fields.ContainsKey('accounts')) {
        if ($fields['accounts'] -ne 'none') {
            $archived = @($fields['accounts'] -split ',')
            if (@($archived | Where-Object { $_ -notin @('A','B','C','D') }).Count) { return $false }
        }
    } else {
        foreach ($slot in @('A','B','C','D')) { if ($fields["has$slot"] -eq '1') { $archived += $slot } }
    }
    $script:currentAccount = $current; $script:archivedAccounts = $archived
    $win.FindName('CurrentAccount').Text = if ($current -eq 'none') { 'NONE' } else { "0x$current" }
    foreach ($slot in @('A','B','C','D')) {
        $isActive = ($current -eq $slot)
        $isArchived = ($archived -contains $slot)
        $subtitle = if ($isActive) { 'mounted // isolated_volume_active' } elseif (-not $isArchived) { 'empty // click to init snapshot' }
            elseif ($fields["acc$slot"] -match '^([^@]+)@(\d{4})-(\d{2})-(\d{2})$') { "sealed // $($Matches[1]) @ $($Matches[3])-$($Matches[4])" }
            else { 'sealed // snapshot_ready' }
        $win.FindName("Account${slot}Subtitle").Text = $subtitle
        $btn = $win.FindName("Btn$slot")
        if ($isActive) {
            $btn.Background = New-Brush '#FF091B16'
            $btn.BorderBrush = New-Brush '#FF00E58B'
            $win.FindName("TopBar$slot").Background = New-Brush '#FF00FF9C'
            $win.FindName("BadgeBg$slot").Background = New-Brush '#FF00E58B'
            $win.FindName("BadgeTxt$slot").Foreground = New-Brush '#FF03140D'
            $win.FindName("StatePill$slot").Background = New-Brush '#2400E58B'
            $win.FindName("StateText$slot").Text = '[ACTIVE]'
            $win.FindName("StateText$slot").Foreground = New-Brush '#FF00FF9C'
        } elseif ($isArchived) {
            $btn.Background = New-Brush '#FF081017'
            $btn.BorderBrush = New-Brush '#FF1B3A4B'
            $win.FindName("TopBar$slot").Background = New-Brush '#FF00D4FF'
            $win.FindName("BadgeBg$slot").Background = New-Brush '#FF0F2532'
            $win.FindName("BadgeTxt$slot").Foreground = New-Brush '#FF00D4FF'
            $win.FindName("StatePill$slot").Background = New-Brush '#1F00D4FF'
            $win.FindName("StateText$slot").Text = '[SEALED]'
            $win.FindName("StateText$slot").Foreground = New-Brush '#FF00D4FF'
        } else {
            $btn.Background = New-Brush '#FF090D12'
            $btn.BorderBrush = New-Brush '#FF182824'
            $win.FindName("TopBar$slot").Background = New-Brush '#FF182824'
            $win.FindName("BadgeBg$slot").Background = New-Brush '#FF12211D'
            $win.FindName("BadgeTxt$slot").Foreground = New-Brush '#FF7A948C'
            $win.FindName("StatePill$slot").Background = New-Brush '#FF10171C'
            $win.FindName("StateText$slot").Text = '[EMPTY]'
            $win.FindName("StateText$slot").Foreground = New-Brush '#FF5E7A72'
        }
    }
    return $true
}
function New-CheckRow([int]$index, [string]$name, [string]$detail, [string]$state) {
    $code = ('0x{0:X2}' -f ($index + 1))
    $d = if ($detail) { $detail } else { 'awaiting probe telemetry...' }
    switch ($state) {
        'ok'   { return [pscustomobject]@{ Code = $code; Name = $name; Detail = $d; StateTag = 'OK';   Color = '#FF00FF9C'; PillBg = '#1C00E58B'; PillBorder = '#4D00E58B' } }
        'warn' { return [pscustomobject]@{ Code = $code; Name = $name; Detail = $d; StateTag = 'WARN'; Color = '#FFFFB020'; PillBg = '#1CFFB020'; PillBorder = '#4DFFB020' } }
        'skip' { return [pscustomobject]@{ Code = $code; Name = $name; Detail = $d; StateTag = 'SKIP'; Color = '#FF7A94A3'; PillBg = '#1A7A94A3'; PillBorder = '#3D7A94A3' } }
        'wait' { return [pscustomobject]@{ Code = $code; Name = $name; Detail = $d; StateTag = 'WAIT'; Color = '#FF638077'; PillBg = '#14638077'; PillBorder = '#33638077' } }
        default { return [pscustomobject]@{ Code = $code; Name = $name; Detail = $d; StateTag = 'FAIL'; Color = '#FFFF3B5C'; PillBg = '#1CFF3B5C'; PillBorder = '#55FF3B5C' } }
    }
}
function Apply-CheckOutput([string]$Text, [int]$ExitCode) {
    $rows.Clear()
    for ($i = 0; $i -lt $checkNames.Count; $i++) { $rows.Add((New-CheckRow $i $checkNames[$i] '' 'wait')) }
    $matched = New-Object 'System.Collections.Generic.HashSet[int]'
    $valid = $ExitCode -eq 0; $hasWarn = $false; $hasSkip = $false
    $passN = 0; $warnN = 0; $failN = 0; $skipN = 0
    foreach ($line in ($Text -split "`r?`n")) {
        $kv = $line -split '=', 2
        if ($kv.Count -ne 2) { continue }
        $state = $kv[1] -split ':', 2
        for ($i = 0; $i -lt $rows.Count; $i++) {
            if ($rows[$i].Name -ne $kv[0]) { continue }
            if (-not $matched.Add($i)) { $valid = $false; break }
            $detail = if ($state.Count -gt 1) { $state[1] } else { '' }
            switch ($state[0]) {
                'ok'   { $passN++; $rows[$i] = New-CheckRow $i $rows[$i].Name $detail 'ok' }
                'warn' { $hasWarn = $true; $warnN++; $rows[$i] = New-CheckRow $i $rows[$i].Name $detail 'warn' }
                'skip' { $hasSkip = $true; $skipN++; $rows[$i] = New-CheckRow $i $rows[$i].Name $detail 'skip' }
                default { $valid = $false; $failN++; $rows[$i] = New-CheckRow $i $rows[$i].Name $detail 'fail' }
            }
            break
        }
    }
    $win.FindName('CountPass').Text = $passN.ToString('00')
    $win.FindName('CountWarn').Text = $warnN.ToString('00')
    $win.FindName('CountFail').Text = $failN.ToString('00')
    $win.FindName('CountSkip').Text = $skipN.ToString('00')
    if ($matched.Count -ne $checkNames.Count) { $valid = $false }
    $script:environmentReady = $valid
    if (-not $valid) {
        Set-Status 'BLOCKED // 未过' ([System.Windows.Media.Color]::FromRgb(0xFF,0x3B,0x5C))
        Set-Banner $(if ($matched.Count -ne $checkNames.Count) { "probe_output_incomplete($($matched.Count)/$($checkNames.Count))，请点击重新安检" } else { '检测到硬性防泄漏阻断项，请执行 ./autofix 一键修复或排查代理 TUN' }) 'error'
    } else {
        $script:environmentReady = $true
        $label = if ($hasWarn) { 'PASS // WARN' } elseif ($hasSkip) { 'PASS // PARTIAL' } else { 'SECURE // 18/18' }
        Set-Status $label ([System.Windows.Media.Color]::FromRgb(0x00,0xFF,0x9C))
        Set-Banner $(if ($hasWarn) { '硬性安全探针已全部放行，存在黄色提醒项建议留意（如 IP 漂移/机房段）' } elseif ($hasSkip) { '硬性安全探针已通过（17/18）；灰色 SKIP 项未启用第三方信誉源，不影响隔离启动' } else { '18/18 全量环境审计通过，可安全挂载任意独立账号槽位启动' }) $(if ($hasWarn) { 'warn' } else { 'success' })
    }
    Set-Busy $false
    return $valid
}
function Show-FirstLaunchNotice([string]$Detail = '') {
    $win.FindName('FirstRunNotice').Visibility = 'Visible'
    $win.FindName('BtnFix').Content = '⚡ ./init 首次配置'
    if (-not $Detail) {
        $Detail = '[INIT_REQUIRED] 请先安装 Claude 桌面版并开启代理 TUN 模式，然后点击右上角「./init 首次配置」。'
    }
    $win.FindName('FirstRunText').Text = $Detail
    Set-Status 'INIT_REQUIRED' ([System.Windows.Media.Color]::FromRgb(0xFF,0xB0,0x20))
    Set-Busy $false
}

function Refresh-Checks {
    if ($script:isBusy) { return }
    if (-not (Test-Path -LiteralPath $CORE -PathType Leaf)) {
        $script:environmentReady = $false
        $rows.Clear()
        for ($i = 0; $i -lt $checkNames.Count; $i++) { $rows.Add((New-CheckRow $i $checkNames[$i] 'core script missing' 'fail')) }
        $win.FindName('CountPass').Text = '00'; $win.FindName('CountWarn').Text = '00'; $win.FindName('CountFail').Text = $checkNames.Count.ToString('00'); $win.FindName('CountSkip').Text = '00'
        Set-Status 'CORE_MISSING' ([System.Windows.Media.Color]::FromRgb(0xFF,0x3B,0x5C)); Set-Banner '未找到核心脚本，请通过 WANHE-ClaudeGuard.exe 一键运行' 'error'; Set-Busy $false; return
    }
    Set-Status 'PROBING…' ([System.Windows.Media.Color]::FromRgb(0xFF,0xB0,0x20)); Set-Banner '正在并发执行 18 项系统级防泄漏探测…' 'info'
    $work = {
        param($core, $base)
        & powershell -NoProfile -ExecutionPolicy Bypass -File $core checkdetail 2>$null | Out-Null
        $checkExit = $LASTEXITCODE
        $checks = if (Test-Path "$base\last-check.txt") { (Get-Content "$base\last-check.txt" -Encoding UTF8) -join "`n" } else { '' }
        $status = (& powershell -NoProfile -ExecutionPolicy Bypass -File $core status 2>$null | Out-String).Trim(); $statusExit = $LASTEXITCODE
        $client = (& powershell -NoProfile -ExecutionPolicy Bypass -File $core get-client 2>$null | Out-String).Trim(); $clientExit = $LASTEXITCODE
        $port = (& powershell -NoProfile -ExecutionPolicy Bypass -File $core get-flclash-controller 2>$null | Out-String).Trim()
        [pscustomobject]@{ Checks = $checks; CheckExit = $checkExit; Status = $status; StatusExit = $statusExit; Client = $client; ClientExit = $clientExit; Port = $port }
    }
    Start-UiOperation 'refresh' $work @($CORE,$BASE)
}
function Switch-To($target) {
    if ($script:isBusy -or $target -notin @('A','B','C','D')) { return }
    if (-not $script:environmentReady) { Set-Banner '上次审计未通过，挂载槽位前必须重新完成全量探测' 'warn' } else { Set-Banner "正在对 VAULT::0x$target 执行切换前安全校验…" 'info' }
    $script:pendingSwitch = $target
    Refresh-Checks
}
function Complete-UiOperation([string]$Operation, $Result) {
    if ($Operation -eq 'refresh') {
        if (-not $Result) { $script:pendingSwitch = ''; $script:environmentReady = $false; Set-Status 'PROBE_ERR' ([System.Windows.Media.Color]::FromRgb(0xFF,0x3B,0x5C)); Set-Banner '核心引擎未返回探测结果' 'error'; Set-Busy $false; return }
        $statusOk = $Result.StatusExit -eq 0 -and (Apply-StatusOutput $Result.Status)
        $clientOk = $Result.ClientExit -eq 0 -and (Apply-ClientOutput $Result.Client)
        if ($Result.Port) { Apply-FlClashPort $Result.Port }
        $checksOk = Apply-CheckOutput $Result.Checks $Result.CheckExit
        $script:environmentReady = $checksOk -and $statusOk -and $clientOk
        if (-not $statusOk -or -not $clientOk) { $script:environmentReady = $false; Set-Status 'STATE_ERR' ([System.Windows.Media.Color]::FromRgb(0xFF,0x3B,0x5C)); Set-Banner '无法读取槽位或代理内核状态，请检查核心脚本' 'error' }
        Set-Busy $false
        if ($script:environmentReady -and $script:pendingSwitch) {
            $next = [string]$script:pendingSwitch
            $script:pendingSwitch = ''
            Set-Status 'MOUNTING' ([System.Windows.Media.Color]::FromRgb(0x00,0xD4,0xFF)); Set-Banner "正在原子交换快照卷至 VAULT::0x$next…" 'info'
            Start-CommandOperation 'switch' @('switch',$next)
        } else {
            $script:pendingSwitch = ''
        }
        return
    }
    $text = if ($Result -and $Result.Text) { [string]$Result.Text } else { '' }
    $exit = if ($Result -and $null -ne $Result.Exit) { [int]$Result.Exit } else { 1 }
    if ($Operation -eq 'first-setup') {
        if ($exit -eq 0 -and $text -match '(?m)^OK:首次配置完成') {
            $win.FindName('FirstRunNotice').Visibility = 'Collapsed'
            $win.FindName('BtnFix').Content = '⚡ ./autofix 一键修复'
            Set-Busy $false
            Refresh-Checks
        } else {
            $detail = $text -split "\r?\n" | Where-Object { $_ -match '^(FIX:)?FAIL:' } | Select-Object -Last 1
            if ($detail) { $detail = $detail -replace '^(FIX:)?FAIL:\s*', '' }
            else { $detail = '首次配置未完成，请确认已开启代理 TUN 模式并同意管理员授权。' }
            Show-FirstLaunchNotice $detail
        }
        return
    }
    if ($Operation -eq 'fix') {
        $line = $text -split "`r?`n" | Where-Object { $_ -match '^FIX:.*(FAIL|✗|无法|未恢复|未完全|未找到|模式|规则|TUN)' } | Select-Object -Last 1
        Set-Banner $(if ($line) { $line.Trim() } elseif ($text) { $text } else { 'autofix 完成' }) $(if ($exit -eq 0 -and $text -notmatch 'FAIL|✗') { 'info' } else { 'error' }); Refresh-Checks; return
    }
    if ($Operation -eq 'switch') {
        if ($exit -eq 0 -and $text -match '(?m)^(OK|INFO):' -and $text -notmatch '(?m)^FAIL:') { Set-Banner '隔离快照切换完成，受保护进程已拉起' 'success' }
        else { Set-Banner $(if ($text) { $text } else { '切换未返回成功结果，请重试' }) 'error' }
        Refresh-Checks; return
    }
    if ($Operation -in @('set-client','set-region','set-flclash-controller')) {
        if ($exit -eq 0 -and $text -match '(?m)^OK:') { Set-Banner ($text -split "`r?`n" | Select-Object -Last 1) 'success' }
        else { Set-Banner $(if ($text) { $text } else { '操作失败，请重试' }) 'error' }
        Refresh-Checks; return
    }
    if ($Operation -like 'tool:*') {
        if ($script:activeToolOutput) { $script:activeToolOutput.Text = if ($text) { $text } else { '[EMPTY_STDOUT]' }
            $script:activeToolOutput.ScrollToEnd() }
        Set-Busy $false; return
    }
    if ($Operation -eq 'open-safe') { Set-Banner $(if ($text) { $text } else { '隔离浏览会话已启动' }) $(if ($exit -eq 0) { 'success' } else { 'error' }); return }
    if ($Operation -in @('snapshot-export','snapshot-import')) {
        [void][System.Windows.MessageBox]::Show($(if ($text) { $text } else { '操作失败' }), $(if ($exit -eq 0) { '加密快照完成' } else { '加密快照失败' }))
        Refresh-Checks
    }
}
function Show-TextTool([string]$Command) {
    if ($script:isBusy) { return }
    if ($script:activeToolOutput) { $script:activeToolOutput.Text = "root@wanhe-guard:~# ./core $Command`r`nexecuting..." }
    Start-CommandOperation "tool:$Command" @($Command)
}
function Show-ToolsWindow {
    if ($script:isBusy) { return }
    $toolsXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="WANHE://TOOLKIT — 安全维护工具箱" Width="660" Height="680" MinWidth="520" MinHeight="520" ResizeMode="CanResize" WindowStartupLocation="CenterOwner" Background="#FF05070A" Foreground="#FFE6F1EE" FontFamily="Consolas, Microsoft YaHei UI">
    <Window.Resources>$sharedStyles</Window.Resources>
    <Grid Margin="20"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <StackPanel Grid.Row="0" Margin="0,0,0,14">
            <TextBlock Text="// SECURITY_TOOLKIT" FontFamily="Consolas" FontSize="10" Foreground="#FF00D4FF"/>
            <TextBlock Text="安全维护与渗透级自检工具箱" FontFamily="Microsoft YaHei UI" FontSize="19" FontWeight="Bold" Margin="0,2,0,0"/>
        </StackPanel>
        <UniformGrid Grid.Row="1" Columns="2">
            <Button x:Name="BtnFingerprint" Content="$ ./fingerprint 设备指纹体检" Margin="0,0,6,7"/><Button x:Name="BtnCliInfo" Content="$ ./cli-info CLI 体检" Margin="6,0,0,7"/>
            <Button x:Name="BtnOpenSafe" Content="$ ./open-safe 一次性隔离浏览…" Margin="0,0,6,7"/><Button x:Name="BtnRegion" Content="$ ./set-region 出口国家适配" Margin="6,0,0,7"/>
            <Button x:Name="BtnSnapshotExport" Content="$ ./export .csnap 加密导出…" Margin="0,0,6,7"/><Button x:Name="BtnSnapshotImport" Content="$ ./import .csnap 加密导入…" Margin="6,0,0,7"/>
        </UniformGrid>
        <Border Grid.Row="2" CornerRadius="3" Background="#FF030508" BorderBrush="#FF1A332B" BorderThickness="1" Padding="11" Margin="0,6,0,0">
            <TextBox x:Name="ToolOutput" Text="root@wanhe-guard:~# 选择上方命令执行只读体检（全部输出仅留存本机）。" FontFamily="Consolas, Microsoft YaHei UI" FontSize="11.5" Foreground="#FF00FF9C" Background="Transparent" BorderThickness="0" IsReadOnly="True" TextWrapping="Wrap" AcceptsReturn="True" VerticalScrollBarVisibility="Auto"/>
        </Border>
        <Button x:Name="BtnCloseTools" Grid.Row="3" Content="EXIT [关闭]" HorizontalAlignment="Right" Margin="0,12,0,0" Padding="16,6"/>
    </Grid>
</Window>
"@
    $toolReader = New-Object System.Xml.XmlNodeReader ([xml]$toolsXaml)
    $toolWin = [Windows.Markup.XamlReader]::Load($toolReader); $toolWin.Owner = $win
    $script:activeToolOutput = $toolWin.FindName('ToolOutput')
    $toolWin.FindName('BtnFingerprint').Add_Click({ Show-TextTool 'fingerprint' })
    $toolWin.FindName('BtnCliInfo').Add_Click({ Show-TextTool 'cli-info' })
    $toolWin.FindName('BtnOpenSafe').Add_Click({ Show-OpenSafeDialog $toolWin })
    $toolWin.FindName('BtnRegion').Add_Click({ if (-not $script:isBusy) { $toolWin.Close(); Set-Banner '正在探测出口国家并重锁时区/地区格式，可能需要管理员授权…' 'info'; Start-CommandOperation 'set-region' @('set-region') } })
    $toolWin.FindName('BtnSnapshotExport').Add_Click({ Show-SnapshotDialog 'export' $toolWin })
    $toolWin.FindName('BtnSnapshotImport').Add_Click({ Show-SnapshotDialog 'import' $toolWin })
    $toolWin.FindName('BtnCloseTools').Add_Click({ $toolWin.Close() })
    $toolWin.Add_Closed({ $script:activeToolOutput = $null })
    [void]$toolWin.ShowDialog()
}
function Show-OpenSafeDialog($Owner) {
    if ($script:isBusy) { return }
    $inputXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="WANHE://OPEN-SAFE — 一次性隔离浏览器" Width="520" Height="235" ResizeMode="NoResize" WindowStartupLocation="CenterOwner" Background="#FF05070A" Foreground="#FFE6F1EE" FontFamily="Consolas, Microsoft YaHei UI">
    <Window.Resources>$sharedStyles</Window.Resources>
    <StackPanel Margin="20">
        <TextBlock Text="// EPHEMERAL_SANDBOX_BROWSER" FontFamily="Consolas" FontSize="10" Foreground="#FF00D4FF"/>
        <TextBlock Text="一次性无痕隔离浏览器" FontFamily="Microsoft YaHei UI" FontSize="17" FontWeight="Bold" Margin="0,2,0,4"/>
        <TextBlock Text="仅支持 http/https；关闭窗口后 Cookie 与临时目录立即销毁" FontSize="10.5" Foreground="#FF7A948C" Margin="0,0,0,12"/>
        <TextBox x:Name="SafeUrl" ToolTip="输入完整 http/https 链接"/>
        <TextBlock x:Name="SafeError" Foreground="#FFFF3B5C" FontSize="11" TextWrapping="Wrap" Margin="0,7,0,0"/>
        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,12,0,0">
            <Button x:Name="BtnCancelSafe" Content="CANCEL" Margin="0,0,8,0"/>
            <Button x:Name="BtnConfirmSafe" Content="LAUNCH 隔离打开" Style="{StaticResource AccentButton}"/>
        </StackPanel>
    </StackPanel>
</Window>
"@
    $inputReader = New-Object System.Xml.XmlNodeReader ([xml]$inputXaml); $inputWin = [Windows.Markup.XamlReader]::Load($inputReader); $inputWin.Owner = $Owner
    $inputWin.FindName('BtnCancelSafe').Add_Click({ $inputWin.Close() })
    $inputWin.FindName('BtnConfirmSafe').Add_Click({
        $url = $inputWin.FindName('SafeUrl').Text.Trim()
        if ($url -notmatch '^https?://\S+$') { $inputWin.FindName('SafeError').Text = '请输入完整 http/https 链接'; return }
        $inputWin.Close(); $Owner.Close(); Set-Banner '正在拉起一次性隔离浏览器…' 'info'; Start-CommandOperation 'open-safe' @('open-safe',$url)
    })
    [void]$inputWin.ShowDialog()
}
function Show-SnapshotDialog([string]$Kind, $Owner) {
    if ($script:isBusy) { return }
    $slots = if ($Kind -eq 'export') { @($script:archivedAccounts | Where-Object { $_ -ne $script:currentAccount }) } else { @('A','B','C','D' | Where-Object { $script:archivedAccounts -notcontains $_ }) }
    if (-not $slots.Count) { [void][System.Windows.MessageBox]::Show($(if ($Kind -eq 'export') { '没有可导出的已归档槽位，请先切换一次完成归档' } else { '没有空账号槽位可导入' }), '加密快照迁移'); return }
    $dialogXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="WANHE://SNAPSHOT — 加密快照迁移" Width="520" Height="440" ResizeMode="NoResize" WindowStartupLocation="CenterOwner" Background="#FF05070A" Foreground="#FFE6F1EE" FontFamily="Consolas, Microsoft YaHei UI">
    <Window.Resources>$sharedStyles</Window.Resources>
    <StackPanel Margin="20">
        <TextBlock Text="// ENCRYPTED_CSNAP_VOLUME" FontFamily="Consolas" FontSize="10" Foreground="#FF00D4FF"/>
        <TextBlock x:Name="SnapshotTitle" FontFamily="Microsoft YaHei UI" FontSize="18" FontWeight="Bold" Margin="0,2,0,4"/>
        <TextBlock Text="Windows .csnap 加密归档卷；密码请妥善保管（无法找回）" FontSize="10.5" Foreground="#FF7A948C" TextWrapping="Wrap" Margin="0,0,0,12"/>
        <TextBlock Text="TARGET_VAULT" FontFamily="Consolas" FontSize="10" Foreground="#FF7A948C"/><ComboBox x:Name="SnapshotSlot" MinHeight="34" Margin="0,4,0,10"/>
        <TextBlock Text="ARCHIVE_PATH" FontFamily="Consolas" FontSize="10" Foreground="#FF7A948C"/><Grid Margin="0,4,0,10"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions><TextBox x:Name="SnapshotPath" IsReadOnly="True"/><Button x:Name="BtnSnapshotBrowse" Grid.Column="1" Content="BROWSE…" Margin="8,0,0,0"/></Grid>
        <TextBlock Text="PASSPHRASE (>= 8 CHARS)" FontFamily="Consolas" FontSize="10" Foreground="#FF7A948C"/><PasswordBox x:Name="SnapshotPassword" Margin="0,4,0,10"/>
        <StackPanel x:Name="SnapshotConfirmPanel"><TextBlock Text="CONFIRM_PASSPHRASE" FontFamily="Consolas" FontSize="10" Foreground="#FF7A948C"/><PasswordBox x:Name="SnapshotConfirm" Margin="0,4,0,0"/></StackPanel>
        <TextBlock x:Name="SnapshotError" Foreground="#FFFF3B5C" FontSize="11" TextWrapping="Wrap" Margin="0,8,0,0"/>
        <Button x:Name="BtnSnapshotSubmit" Content="EXECUTE 执行" HorizontalAlignment="Right" Style="{StaticResource AccentButton}" Margin="0,12,0,0"/>
    </StackPanel>
</Window>
"@
    $dialogReader = New-Object System.Xml.XmlNodeReader ([xml]$dialogXaml); $dialogWin = [Windows.Markup.XamlReader]::Load($dialogReader); $dialogWin.Owner = $Owner
    $dialogWin.FindName('SnapshotTitle').Text = if ($Kind -eq 'export') { '导出加密账号快照' } else { '导入加密账号快照' }
    if ($Kind -eq 'import') { $dialogWin.FindName('SnapshotConfirmPanel').Visibility = 'Collapsed'; $dialogWin.Height = 370 }
    foreach ($slot in $slots) { [void]$dialogWin.FindName('SnapshotSlot').Items.Add($slot) }
    $dialogWin.FindName('SnapshotSlot').SelectedIndex = 0
    $dialogWin.FindName('BtnSnapshotBrowse').Add_Click({
        if ($Kind -eq 'export') {
            $dialog = New-Object Microsoft.Win32.SaveFileDialog; $dialog.FileName = "account-$($dialogWin.FindName('SnapshotSlot').SelectedItem).csnap"; $dialog.Filter = 'Claude 加密快照|*.csnap'; $dialog.DefaultExt = '.csnap'; $dialog.AddExtension = $true
        } else {
            $dialog = New-Object Microsoft.Win32.OpenFileDialog; $dialog.Filter = 'Claude 加密快照|*.csnap'
        }
        if ($dialog.ShowDialog() -eq $true) { $dialogWin.FindName('SnapshotPath').Text = $dialog.FileName }
    })
    $dialogWin.FindName('BtnSnapshotSubmit').Add_Click({
        $slot = [string]$dialogWin.FindName('SnapshotSlot').SelectedItem; $path = $dialogWin.FindName('SnapshotPath').Text.Trim()
        $password = $dialogWin.FindName('SnapshotPassword').Password
        if (-not $path -or $password.Length -lt 8) { $dialogWin.FindName('SnapshotError').Text = '请选择文件并输入至少 8 位密码'; return }
        if ($Kind -eq 'export' -and $password -cne $dialogWin.FindName('SnapshotConfirm').Password) { $dialogWin.FindName('SnapshotError').Text = '两次密码不一致'; return }
        $args = if ($Kind -eq 'export') { @('snapshot-export',$slot,$path,'--password-stdin') } else { @('snapshot-import',$path,$slot,'--password-stdin') }
        $dialogWin.Close(); $Owner.Close(); Set-Banner '正在校验并处理加密快照卷…' 'info'; Start-CommandOperation "snapshot-$Kind" $args $password
    })
    [void]$dialogWin.ShowDialog()
}
function Show-CheckSettings {
    $configJson = Invoke-Core @('get-check-config')
    if ($script:lastCoreExit -ne 0 -or [string]::IsNullOrWhiteSpace($configJson)) { [void][System.Windows.MessageBox]::Show('无法读取检查设置，请确认核心脚本已就绪。', '审计规则集'); return }
    try { $config = $configJson | ConvertFrom-Json -ErrorAction Stop } catch { [void][System.Windows.MessageBox]::Show('检查设置格式无效，请恢复默认设置。', '审计规则集'); return }
    $settingsXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="WANHE://RULESET — 审计规则集配置" Width="560" Height="650" MinWidth="500" MinHeight="520" ResizeMode="CanResize" WindowStartupLocation="CenterOwner" Background="#FF05070A" Foreground="#FFE6F1EE" FontFamily="Consolas, Microsoft YaHei UI">
    <Window.Resources>$sharedStyles</Window.Resources>
    <Grid Margin="20"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <StackPanel Grid.Row="0" Margin="0,0,0,12">
            <TextBlock Text="// AUDIT_RULESET_CONFIG" FontFamily="Consolas" FontSize="10" Foreground="#FF00D4FF"/>
            <TextBlock Text="18 项审计规则集配置" FontFamily="Microsoft YaHei UI" FontSize="19" FontWeight="Bold" Margin="0,2,0,0"/>
        </StackPanel>
        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto"><StackPanel>
            <Border Style="{StaticResource PanelStyle}" Padding="14" Margin="0,0,0,10"><StackPanel>
                <TextBlock Text="OPTIONAL_PROBES (10 项可自定义非关键探针)" FontFamily="Consolas, Microsoft YaHei UI" FontWeight="Bold" FontSize="11.5" Foreground="#FF00E58B" Margin="0,0,0,10"/>
                <UniformGrid Columns="2">
                    <CheckBox x:Name="Check_IP" Content="IP 与上次一致" Margin="0,5"/><CheckBox x:Name="Check_DNS" Content="DNS 走隧道" Margin="0,5"/>
                    <CheckBox x:Name="Check_WebRTC" Content="WebRTC STUN 探测" Margin="0,5"/><CheckBox x:Name="Check_Locale" Content="客户端语言" Margin="0,5"/>
                    <CheckBox x:Name="Check_ASN" Content="ASN 网络属性" Margin="0,5"/><CheckBox x:Name="Check_Eco" Content="生态可达性" Margin="0,5"/>
                    <CheckBox x:Name="Check_Purity" Content="IP 纯净度" Margin="0,5"/><CheckBox x:Name="Check_ProxyFlag" Content="IP 代理标记" Margin="0,5"/>
                    <CheckBox x:Name="Check_Datacenter" Content="IP 机房属性" Margin="0,5"/><CheckBox x:Name="Check_Blacklist" Content="IP 黑名单" Margin="0,5"/>
                </UniformGrid>
                <TextBlock Text=":: 代理内核 / TUN / 出口国家 / 保镖急停 / 账号归档等硬性防泄漏探针不可关闭。" FontSize="10" Foreground="#FF6D877F" TextWrapping="Wrap" Margin="0,10,0,0"/>
            </StackPanel></Border>
            <Border Style="{StaticResource PanelStyle}" Padding="14" Margin="0,0,0,10"><StackPanel>
                <CheckBox x:Name="CheckAllow" Content="将上述非关键探针失败降级为 WARN 提醒" Margin="0,4"/>
                <TextBlock Text="不影响硬性项拦截，也不会自动关闭探测。" FontSize="10" Foreground="#FF6D877F" Margin="24,2,0,9"/>
                <CheckBox x:Name="CheckLogging" Content="启用本机脱敏诊断日志" Margin="0,4"/>
                <TextBlock Text="仅记录命令、退出码、耗时与状态，绝不记录 IP 或凭据。" FontSize="10" Foreground="#FF6D877F" Margin="24,2,0,0"/>
            </StackPanel></Border>
            <Border Style="{StaticResource PanelStyle}" Padding="14"><StackPanel>
                <Button x:Name="BtnExportInSettings" Content="$ export-diag 导出脱敏日志…" HorizontalAlignment="Left"/>
                <TextBlock Text="%USERPROFILE%\.claude-switcher\logs\client.log" FontFamily="Consolas" FontSize="10" Foreground="#FF6D877F" Margin="0,8,0,0"/>
            </StackPanel></Border>
        </StackPanel></ScrollViewer>
        <StackPanel Grid.Row="2" Margin="0,12,0,0">
            <TextBlock x:Name="SettingsMessage" Text="" FontSize="11" Foreground="#FFFFB020" TextWrapping="Wrap" Margin="0,0,0,8"/>
            <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                <Button x:Name="BtnDefaults" Content="RESET 默认"/>
                <Button x:Name="BtnSaveSettings" Content="APPLY 保存并复检" Style="{StaticResource AccentButton}" Margin="9,0,0,0"/>
            </StackPanel>
        </StackPanel>
    </Grid>
</Window>
"@
    $settingsReader = New-Object System.Xml.XmlNodeReader ([xml]$settingsXaml); $settingsWin = [Windows.Markup.XamlReader]::Load($settingsReader); $settingsWin.Owner = $win
    $map = @(@{ Name = 'IP一致'; Control = 'Check_IP' },@{ Name = 'DNS'; Control = 'Check_DNS' },@{ Name = 'WebRTC'; Control = 'Check_WebRTC' },@{ Name = '客户端语言'; Control = 'Check_Locale' },@{ Name = 'ASN属性'; Control = 'Check_ASN' },@{ Name = '生态可达性'; Control = 'Check_Eco' },@{ Name = 'IP纯净度'; Control = 'Check_Purity' },@{ Name = 'IP代理标记'; Control = 'Check_ProxyFlag' },@{ Name = 'IP机房属性'; Control = 'Check_Datacenter' },@{ Name = 'IP黑名单'; Control = 'Check_Blacklist' })
    $disabled = @($config.disabled); foreach ($item in $map) { $settingsWin.FindName($item.Control).IsChecked = ($disabled -notcontains $item.Name) }
    $settingsWin.FindName('CheckAllow').IsChecked = [bool]$config.allowOptionalFailures; $settingsWin.FindName('CheckLogging').IsChecked = [bool]$config.logging
    $settingsWin.FindName('BtnDefaults').Add_Click({ foreach ($item in $map) { $settingsWin.FindName($item.Control).IsChecked = $true }; $settingsWin.FindName('CheckAllow').IsChecked = $false; $settingsWin.FindName('CheckLogging').IsChecked = $true; $settingsWin.FindName('SettingsMessage').Text = '已恢复默认规则，点击保存后生效' })
    $settingsWin.FindName('BtnSaveSettings').Add_Click({
        $newDisabled = @(); foreach ($item in $map) { if ($settingsWin.FindName($item.Control).IsChecked -ne $true) { $newDisabled += $item.Name } }
        $newConfig = [pscustomobject]@{ disabled = @($newDisabled); allowOptionalFailures = [bool]$settingsWin.FindName('CheckAllow').IsChecked; logging = [bool]$settingsWin.FindName('CheckLogging').IsChecked }
        if ($null -ne $config.ipReputation) {
            $newConfig | Add-Member -NotePropertyName ipReputation -NotePropertyValue ([pscustomobject]@{
                url = [string]$config.ipReputation.url
                threshold = [double]$config.ipReputation.threshold
                cacheDays = [int]$config.ipReputation.cacheDays
            })
        }
        $saveResult = Invoke-Core @('set-check-config', ($newConfig | ConvertTo-Json -Depth 4 -Compress))
        if ($script:lastCoreExit -ne 0 -or $saveResult -notmatch '(?m)^OK:') { $settingsWin.FindName('SettingsMessage').Text = '保存失败，请检查配置后重试'; return }
        $settingsWin.FindName('SettingsMessage').Text = '规则已保存，正在触发复检'; Refresh-Checks
    })
    $settingsWin.FindName('BtnExportInSettings').Add_Click({ Export-DiagnosticLog }); [void]$settingsWin.ShowDialog()
}
function Export-DiagnosticLog {
    $dialog = New-Object Microsoft.Win32.SaveFileDialog; $dialog.Title = '导出脱敏诊断日志'; $dialog.FileName = 'wanhe-claude-guard-diagnostics.zip'; $dialog.DefaultExt = '.zip'; $dialog.Filter = 'ZIP 压缩包|*.zip'; $dialog.AddExtension = $true
    if ($dialog.ShowDialog() -ne $true) { return }
    $result = Invoke-Core @('export-diagnostics', $dialog.FileName)
    if ($script:lastCoreExit -eq 0 -and $result -match '(?m)^OK:') { [void][System.Windows.MessageBox]::Show($result, '诊断日志已导出') } else { [void][System.Windows.MessageBox]::Show('诊断日志导出失败，请重试。', '导出失败') }
}

$script:checkJob = $null; $script:checkTimer = $null; $script:checkManual = $false
$script:updateJob = $null; $script:updateTimer = $null; $script:updateRunning = $false; $script:latestVersion = ''
function Get-UiVersion {
    $vf = Join-Path $BASE 'version.txt'
    if (Test-Path -LiteralPath $vf) { try { $v = ([string](Get-Content -LiteralPath $vf -Raw -Encoding UTF8 -ErrorAction Stop)).Trim(); if ($v) { return $v } } catch {} }
    return 'unknown'
}
function ConvertFrom-UpdateOutput([string]$text) { $map = @{}; foreach ($line in ($text -split "`r?`n")) { $kv = $line -split '=', 2; if ($kv.Count -eq 2) { $map[$kv[0].Trim()] = $kv[1].Trim() } }; return $map }
function Write-UpdateCache([string]$status, [string]$latest) { try { $obj = [pscustomobject]@{ checkedAt = (Get-Date).ToString('o'); latest = $latest; status = $status }; [IO.File]::WriteAllText((Join-Path $BASE 'update-check.json'), ($obj | ConvertTo-Json -Compress), (New-Object Text.UTF8Encoding($false))) } catch {} }
function Read-UpdateCache { $p = Join-Path $BASE 'update-check.json'; if (-not (Test-Path -LiteralPath $p)) { return $null }; try { return (Get-Content -LiteralPath $p -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json) } catch { return $null } }
function Test-UpdateCacheFresh($cache) { if (-not $cache -or -not $cache.checkedAt) { return $false }; try { $hours = ((Get-Date) - [DateTime]::Parse([string]$cache.checkedAt, [Globalization.CultureInfo]::InvariantCulture)).TotalHours; return ($hours -ge 0 -and $hours -lt 24) } catch { return $false } }
function Set-UpdateText([string]$text, [string]$hex) { $win.FindName('UpdateText').Text = $text; $win.FindName('UpdateText').Foreground = New-Brush $hex }
function Show-UpdateAvailable([string]$latest) { $script:latestVersion = $latest; Set-UpdateText "发现核心新版本 v$latest（当前 v$(Get-UiVersion)）" '#FFCFFAFE'; $win.FindName('BtnUpdate').Visibility = 'Visible'; $win.FindName('BtnUpdate').IsEnabled = -not $script:isBusy; $win.FindName('BtnLater').Content = '忽略'; $win.FindName('BtnLater').Visibility = 'Visible'; $win.FindName('UpdateBar').Visibility = 'Visible' }
function Show-UpdateNote([string]$text, [bool]$isError) { $script:latestVersion = ''; Set-UpdateText $text $(if ($isError) { '#FFFF3B5C' } else { '#FFCFFAFE' }); $win.FindName('BtnUpdate').Visibility = 'Collapsed'; $win.FindName('BtnLater').Content = '关闭'; $win.FindName('BtnLater').Visibility = 'Visible'; $win.FindName('UpdateBar').Visibility = 'Visible' }
function Show-UpdateChecking { Set-UpdateText '正在检查核心脚本版本…' '#FFCFFAFE'; $win.FindName('BtnUpdate').Visibility = 'Collapsed'; $win.FindName('BtnLater').Content = '关闭'; $win.FindName('BtnLater').Visibility = 'Visible'; $win.FindName('UpdateBar').Visibility = 'Visible' }
function Start-UpdateCheck([bool]$manual) {
    if ($script:updateRunning) { return }
    if ($script:checkJob) { if ($script:checkJob.State -in @('Running','NotStarted')) { if ($manual) { $script:checkManual = $true; Show-UpdateChecking }; return }; Remove-Job $script:checkJob -Force -ErrorAction SilentlyContinue; $script:checkJob = $null }
    if (-not $manual) { $cache = Read-UpdateCache; if (Test-UpdateCacheFresh $cache) { if ($cache.status -eq 'update_available' -and $cache.latest) { Show-UpdateAvailable ([string]$cache.latest); return }; if ($cache.status -eq 'dismissed') { return } } }
    if ($script:checkTimer) { $script:checkTimer.Stop(); $script:checkTimer = $null }
    $script:checkManual = $manual; if ($manual) { Show-UpdateChecking }
    try { $script:checkJob = Start-Job -ScriptBlock { param($core) & powershell -NoProfile -ExecutionPolicy Bypass -File $core check-update 2>$null } -ArgumentList $CORE } catch { $script:checkJob = $null; if ($manual) { Show-UpdateNote ("检查更新失败：" + $_.Exception.Message) $true }; return }
    $script:checkTimer = New-Object System.Windows.Threading.DispatcherTimer; $script:checkTimer.Interval = [TimeSpan]::FromMilliseconds(500)
    $script:checkTimer.Add_Tick({
        if (-not $script:checkJob) { $script:checkTimer.Stop(); return }
        if ($script:checkJob.State -notin @('Completed','Failed','Stopped')) { return }
        $script:checkTimer.Stop(); $out = (Receive-Job $script:checkJob -ErrorAction SilentlyContinue | Out-String); Remove-Job $script:checkJob -Force -ErrorAction SilentlyContinue; $script:checkJob = $null
        $kv = ConvertFrom-UpdateOutput $out; $manualNow = [bool]$script:checkManual
        if ($kv['STATUS'] -eq 'update_available' -and $kv['LATEST']) { Show-UpdateAvailable ([string]$kv['LATEST']); Write-UpdateCache 'update_available' ([string]$kv['LATEST']) }
        elseif ($manualNow) { if ($kv['STATUS'] -eq 'latest') { Show-UpdateNote ("当前已是最新核心 v" + $kv['LATEST']) $false; Write-UpdateCache 'latest' ([string]$kv['LATEST']) } else { Show-UpdateNote ("检查更新失败：" + $(if ($kv['MESSAGE']) { $kv['MESSAGE'] } else { '无法获取更新信息' })) $true } }
        elseif ($kv['STATUS'] -eq 'latest') { Write-UpdateCache 'latest' ([string]$kv['LATEST']) }
    }); $script:checkTimer.Start()
}

$win.FindName('BtnRefresh').Add_Click({ Refresh-Checks })
$win.FindName('BtnOpenWebCheck').Add_Click({ Start-Process 'https://ai.wanhe.info/tools/network-check/' })
$win.FindName('BtnOpenNetworkEnv').Add_Click({ Start-Process 'https://ai.wanhe.info/network-env/' })
$win.FindName('BtnOpenToolsCard').Add_Click({ Show-ToolsWindow })
$win.FindName('BtnFix').Add_Click({
    if ($script:isBusy) { return }
    $first = Test-Path -LiteralPath $firstLaunchPending
    $command = if ($first) { 'first-setup' } else { 'fix' }
    $caption = if ($first) { '完成首次配置' } else { '一键修复环境' }
    $details = "此操作需要 Windows 管理员授权。将按需调整时区、关闭网卡 IPv6、清理 DNS 缓存，并注册登录后启动的断网急停守护。首次配置还会调整当前用户的地区格式。使用 Clash Verge 时可能更新其置顶规则并重启客户端。是否继续？"
    $choice = [System.Windows.MessageBox]::Show($win, $details, $caption, 'YesNo', 'Question', 'No')
    if ($choice -ne [System.Windows.MessageBoxResult]::Yes) { return }
    Set-Status 'ELEVATING…' ([System.Windows.Media.Color]::FromRgb(0xFF,0xB0,0x20))
    Set-Banner '正在拉起管理员配置流程，请留意 UAC 授权弹窗…' 'info'
    if ($first) { $win.FindName('FirstRunText').Text = '[ELEVATING] 正在执行首次配置，请留意 Windows 管理员授权窗口。' }
    Start-CommandOperation $command @($command)
})
foreach ($slot in @('A','B','C','D')) { $win.FindName("Btn$slot").Add_Click({ Switch-To $slot }.GetNewClosure()) }
$win.FindName('ProxyClient').Add_SelectionChanged({ if ($script:suppressClientEvent -or $script:isBusy) { return }; $selected = $win.FindName('ProxyClient').SelectedItem; if (-not $selected) { return }; $mode = [string]$selected.Tag; if ($clientModes -contains $mode -and $mode -ne $script:currentClient) { Set-Banner "set-client => $mode" 'info'; Start-CommandOperation 'set-client' @('set-client',$mode) } })
$win.FindName('FlClashPort').Add_LostFocus({ if ($script:suppressPortEvent -or $script:isBusy -or -not $script:portLoaded) { return }; $raw = ([string]$win.FindName('FlClashPort').Text).Trim(); if (-not $raw) { $raw = 'auto' }; if ($raw -eq $script:savedFlClashPort) { return }; Start-CommandOperation 'set-flclash-controller' @('set-flclash-controller',$raw) })
$win.FindName('BtnTools').Add_Click({ Show-ToolsWindow }); $win.FindName('BtnSettings').Add_Click({ Show-CheckSettings }); $win.FindName('BtnDiagnostics').Add_Click({ Export-DiagnosticLog })
$win.FindName('BtnCheckUpdate').Add_Click({ if ($script:updateRunning -or $script:isBusy) { return }; Remove-Item -LiteralPath (Join-Path $BASE 'update-check.json') -Force -ErrorAction SilentlyContinue; Start-UpdateCheck $true })
$win.FindName('BtnLater').Add_Click({ if ($script:checkJob) { Stop-Job $script:checkJob -ErrorAction SilentlyContinue; Remove-Job $script:checkJob -Force -ErrorAction SilentlyContinue; $script:checkJob = $null }; if ($script:checkTimer) { $script:checkTimer.Stop() }; $win.FindName('UpdateBar').Visibility = 'Collapsed'; Write-UpdateCache 'dismissed' $(if ($script:latestVersion) { [string]$script:latestVersion } else { '' }) })
$win.FindName('BtnUpdate').Add_Click({
    if ($script:updateRunning -or $script:isBusy) { return }
    $script:updateRunning = $true; $win.FindName('BtnUpdate').IsEnabled = $false; $win.FindName('BtnLater').IsEnabled = $false; $win.FindName('BtnCheckUpdate').IsEnabled = $false
    if ($script:updateTimer) { $script:updateTimer.Stop(); $script:updateTimer = $null }; Set-UpdateText '正在下载并校验更新…' '#FFCFFAFE'
    try { $script:updateJob = Start-Job -ScriptBlock { param($core) & powershell -NoProfile -ExecutionPolicy Bypass -File $core update-now 2>$null } -ArgumentList $CORE } catch { $script:updateRunning = $false; $win.FindName('BtnUpdate').IsEnabled = $true; $win.FindName('BtnLater').IsEnabled = $true; $win.FindName('BtnCheckUpdate').IsEnabled = $true; Set-UpdateText ("更新失败：" + $_.Exception.Message) '#FFFF3B5C'; return }
    $script:updateTimer = New-Object System.Windows.Threading.DispatcherTimer; $script:updateTimer.Interval = [TimeSpan]::FromMilliseconds(500)
    $script:updateTimer.Add_Tick({
        if (-not $script:updateJob) { $script:updateTimer.Stop(); return }; if ($script:updateJob.State -notin @('Completed','Failed','Stopped')) { return }
        $script:updateTimer.Stop(); $out = (Receive-Job $script:updateJob -ErrorAction SilentlyContinue | Out-String); Remove-Job $script:updateJob -Force -ErrorAction SilentlyContinue; $script:updateJob = $null; $script:updateRunning = $false
        $kv = ConvertFrom-UpdateOutput $out
        if ($kv['STATUS'] -eq 'updated') {
            Set-UpdateText '更新完成，正在重启终端' '#FF00FF9C'; Write-UpdateCache 'latest' ([string]$kv['LATEST'])
            if ($script:checkJob) { Stop-Job $script:checkJob -ErrorAction SilentlyContinue; Remove-Job $script:checkJob -Force -ErrorAction SilentlyContinue; $script:checkJob = $null }
            Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + "$BASE\SwitcherUI.ps1" + '"'); $win.Close()
        } elseif ($kv['STATUS'] -eq 'latest') { $win.FindName('BtnUpdate').IsEnabled = $true; $win.FindName('BtnLater').IsEnabled = $true; $win.FindName('BtnCheckUpdate').IsEnabled = $true; Show-UpdateNote '已是最新版本' $false; Write-UpdateCache 'latest' ([string]$kv['LATEST']) }
        else { Set-UpdateText ("更新失败：" + $(if ($kv['MESSAGE']) { $kv['MESSAGE'] } else { '更新失败，请稍后重试' })) '#FFFF3B5C'; $win.FindName('BtnUpdate').IsEnabled = $true; $win.FindName('BtnLater').IsEnabled = $true; $win.FindName('BtnCheckUpdate').IsEnabled = $true }
    }); $script:updateTimer.Start()
})
$win.Add_SizeChanged({
    $compact = $win.ActualWidth -lt 980
    $tiny = $win.ActualWidth -lt 740
    $sidebarWidth = if ($tiny) { 0 } elseif ($compact) { 68 } else { 228 }
    $win.FindName('MainLayout').ColumnDefinitions[0].Width = [Windows.GridLength]::new($sidebarWidth)
    $win.FindName('Sidebar').Visibility = $(if ($tiny) { 'Collapsed' } else { 'Visible' })
    foreach ($name in @('BrandDescription','GuardCard','WanheCard')) {
        $win.FindName($name).Visibility = $(if ($compact) { 'Collapsed' } else { 'Visible' })
    }
    foreach ($pair in @(@('ActiveNavLabel','ActiveNavCompactLabel'), @('NavToolsLabel','NavToolsCompactLabel'), @('NavSettingsLabel','NavSettingsCompactLabel'))) {
        $win.FindName($pair[0]).Visibility = $(if ($compact) { 'Collapsed' } else { 'Visible' })
        $win.FindName($pair[1]).Visibility = $(if ($compact) { 'Visible' } else { 'Collapsed' })
    }
    $header = $win.FindName('HeaderGrid')
    $headerColumns = if ($tiny) { 1 } else { 2 }
    if ($header.ColumnDefinitions.Count -ne $headerColumns) {
        $header.ColumnDefinitions.Clear(); $header.RowDefinitions.Clear()
        $widths = if ($tiny) { @('*') } else { @('*','Auto') }
        foreach ($width in $widths) {
            $definition = New-Object System.Windows.Controls.ColumnDefinition
            $definition.Width = (New-Object System.Windows.GridLengthConverter).ConvertFromString($width)
            [void]$header.ColumnDefinitions.Add($definition)
        }
        for ($i = 0; $i -lt $headerColumns; $i++) { [void]$header.RowDefinitions.Add((New-Object System.Windows.Controls.RowDefinition)) }
    }
    $actions = $win.FindName('HeaderActions')
    [Windows.Controls.Grid]::SetColumn($actions, $(if ($tiny) { 0 } else { 1 }))
    [Windows.Controls.Grid]::SetRow($actions, $(if ($tiny) { 1 } else { 0 }))
    $actions.Margin = [Windows.Thickness]::new(0, $(if ($tiny) { 12 } else { 0 }), 0, 0)
    foreach ($pair in @(@('HeroGrid','ProxyCard'), @('BottomGrid','BottomSidePanel'))) {
        $grid = $win.FindName($pair[0]); $second = $win.FindName($pair[1])
        $desired = if ($compact) { 1 } else { 3 }
        if ($grid.ColumnDefinitions.Count -ne $desired) {
            $grid.ColumnDefinitions.Clear(); $grid.RowDefinitions.Clear()
            $widths = if ($compact) { @('*') } elseif ($pair[0] -eq 'BottomGrid') { @('13*','12','7*') } else { @('3*','12','2*') }
            foreach ($width in $widths) {
                $definition = New-Object System.Windows.Controls.ColumnDefinition
                $definition.Width = (New-Object System.Windows.GridLengthConverter).ConvertFromString($width)
                [void]$grid.ColumnDefinitions.Add($definition)
            }
            if ($compact) { for ($i = 0; $i -lt 2; $i++) { [void]$grid.RowDefinitions.Add((New-Object System.Windows.Controls.RowDefinition)) } }
        }
        [Windows.Controls.Grid]::SetColumn($second, $(if ($compact) { 0 } else { 2 }))
        [Windows.Controls.Grid]::SetRow($second, $(if ($compact) { 1 } else { 0 }))
        $second.Margin = [Windows.Thickness]::new(0, $(if ($compact) { 12 } else { 0 }), 0, 0)
    }
    $accountGrid = $win.FindName('AccountGrid')
    $columns = if ($compact) { 2 } else { 4 }
    if ($accountGrid.ColumnDefinitions.Count -eq $columns) { return }
    $accountGrid.ColumnDefinitions.Clear()
    $accountGrid.RowDefinitions.Clear()
    for ($i = 0; $i -lt $columns; $i++) { [void]$accountGrid.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition)) }
    for ($i = 0; $i -lt [Math]::Ceiling(4 / $columns); $i++) { [void]$accountGrid.RowDefinitions.Add((New-Object System.Windows.Controls.RowDefinition)) }
    foreach ($slot in @('A','B','C','D')) {
        $index = [Array]::IndexOf(@('A','B','C','D'), $slot)
        [Windows.Controls.Grid]::SetColumn($win.FindName("Btn$slot"), ($index % $columns))
        [Windows.Controls.Grid]::SetRow($win.FindName("Btn$slot"), [Math]::Floor($index / $columns))
    }
})
$win.Add_ContentRendered({
    if (Test-Path -LiteralPath $firstLaunchPending) {
        $modePath = Join-Path $BASE 'proxy-mode.txt'
        $mode = Get-Content -LiteralPath $modePath -Raw -ErrorAction SilentlyContinue
        if ($mode) { [void](Apply-ClientOutput "client=$($mode.Trim())") }
        Show-FirstLaunchNotice
    } else {
        Start-UpdateCheck $false
        Refresh-Checks
    }
})
$win.Add_Closing({ if ($script:isBusy -or $script:updateRunning) { $_.Cancel = $true; Set-Banner '正在执行写入或切换操作，请等待完成后再关闭' 'warn' } })
$win.Add_Closed({ foreach ($timer in @($script:uiTimer,$script:checkTimer,$script:updateTimer)) { if ($timer) { $timer.Stop() } }; foreach ($job in @($script:uiJob,$script:checkJob,$script:updateJob)) { if ($job) { Stop-Job $job -ErrorAction SilentlyContinue; Remove-Job $job -Force -ErrorAction SilentlyContinue } } })
[void]$win.ShowDialog()
