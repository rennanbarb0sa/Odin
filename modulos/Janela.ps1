# ROdin - a interface (XAML): o desenho de todas as páginas da janela.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

$xamlText = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="ROdin" Width="1300" Height="860" MinWidth="1020" MinHeight="660"
        Background="#161619" Foreground="#FFFFFF" FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="14"
        WindowStartupLocation="CenterScreen">
  <Window.Resources>
    <FontFamily x:Key="Icons">Segoe Fluent Icons, Segoe MDL2 Assets</FontFamily>
    <!-- Botões -->
    <Style TargetType="Button">
      <Setter Property="Background" Value="__ACC__"/>
      <Setter Property="Foreground" Value="__ACCFG__"/>
      <Setter Property="BorderBrush" Value="Transparent"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="16,7"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="MinHeight" Value="36"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="10" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.9"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.72"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Ghost" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="#2C2C32"/><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="BorderBrush" Value="#3A3A42"/>
    </Style>
    <Style x:Key="Danger" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="#C42B1C"/><Setter Property="Foreground" Value="#FFFFFF"/>
    </Style>
    <Style x:Key="IconBtn" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="Transparent"/><Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="FontFamily" Value="{StaticResource Icons}"/><Setter Property="FontSize" Value="16"/>
      <Setter Property="Padding" Value="10,6"/><Setter Property="Margin" Value="0"/>
    </Style>
    <!-- Cartões e textos -->
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="#26262B"/>
      <Setter Property="BorderBrush" Value="#2E2E34"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="16"/>
      <Setter Property="Padding" Value="20,18"/>
      <Setter Property="Margin" Value="0,0,12,12"/>
      <!--HOVER--><Setter Property="RenderTransform"><Setter.Value><TranslateTransform/></Setter.Value></Setter>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Setter Property="BorderBrush" Value="#3A3A42"/>
          <Trigger.EnterActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(TranslateTransform.Y)" To="-3" Duration="0:0:0.16"><DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction></DoubleAnimation></Storyboard></BeginStoryboard></Trigger.EnterActions>
          <Trigger.ExitActions><BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(TranslateTransform.Y)" To="0" Duration="0:0:0.2"><DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction></DoubleAnimation></Storyboard></BeginStoryboard></Trigger.ExitActions>
        </Trigger>
      </Style.Triggers><!--/HOVER-->
    </Style>
    <Style x:Key="H1" TargetType="TextBlock"><Setter Property="FontSize" Value="30"/><Setter Property="FontWeight" Value="Bold"/><Setter Property="Margin" Value="0,0,0,2"/><Setter Property="FontFamily" Value="Segoe UI Variable Display, Segoe UI"/></Style>
    <Style x:Key="H2" TargetType="TextBlock"><Setter Property="FontSize" Value="16"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Margin" Value="0,0,0,10"/></Style>
    <Style x:Key="Sub" TargetType="TextBlock"><Setter Property="Foreground" Value="#B9B9C2"/><Setter Property="TextWrapping" Value="Wrap"/><Setter Property="LineHeight" Value="19"/></Style>
    <Style x:Key="Switch" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Focusable" Value="False"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Grid Width="40" Height="20" Background="Transparent">
              <Border x:Name="trk" CornerRadius="10" Background="#14FFFFFF" BorderBrush="#9D9D9D" BorderThickness="1"/>
              <Ellipse x:Name="th" Width="12" Height="12" Fill="#C5C5C5" HorizontalAlignment="Left" Margin="4,0,0,0"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="trk" Property="Background" Value="__ACC__"/><Setter TargetName="trk" Property="BorderBrush" Value="__ACC__"/>
                <Setter TargetName="th" Property="Fill" Value="#1B1B1B"/><Setter TargetName="th" Property="HorizontalAlignment" Value="Right"/><Setter TargetName="th" Property="Margin" Value="0,0,4,0"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.35"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Big" TargetType="TextBlock"><Setter Property="FontSize" Value="28"/><Setter Property="FontWeight" Value="SemiBold"/></Style>
    <!-- CheckBox estilo Windows 11 -->
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="Margin" Value="0,5,18,5"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <StackPanel Orientation="Horizontal" Background="Transparent">
              <Border x:Name="box" Width="20" Height="20" CornerRadius="8" BorderThickness="1" BorderBrush="#8AFFFFFF" Background="#0AFFFFFF" VerticalAlignment="Center">
                <TextBlock x:Name="chk" Text="&#xE73E;" FontFamily="{StaticResource Icons}" FontSize="12" Foreground="__ACCFG__" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
              </Border>
              <ContentPresenter Margin="9,0,0,0" VerticalAlignment="Center"/>
            </StackPanel>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="box" Property="BorderBrush" Value="#C8FFFFFF"/></Trigger>
              <Trigger Property="IsChecked" Value="True"><Setter TargetName="box" Property="Background" Value="__ACC__"/><Setter TargetName="box" Property="BorderBrush" Value="__ACC__"/><Setter TargetName="chk" Property="Visibility" Value="Visible"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- TextBox -->
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="#0FFFFFFF"/><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="BorderBrush" Value="#17FFFFFF"/>
      <Setter Property="BorderThickness" Value="1"/><Setter Property="CaretBrush" Value="#FFFFFF"/><Setter Property="Padding" Value="8,6"/><Setter Property="SelectionBrush" Value="__ACC__"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="8">
              <Grid>
                <ScrollViewer x:Name="PART_ContentHost" Margin="{TemplateBinding Padding}" VerticalAlignment="{TemplateBinding VerticalContentAlignment}"/>
                <Border x:Name="line" Height="1" VerticalAlignment="Bottom" Background="#8AFFFFFF" CornerRadius="0,0,8,8"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#15FFFFFF"/></Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="line" Property="Background" Value="__ACC__"/><Setter TargetName="line" Property="Height" Value="2"/><Setter TargetName="b" Property="Background" Value="#4D000000"/></Trigger>
              <Trigger Property="IsReadOnly" Value="True"><Setter TargetName="line" Property="Visibility" Value="Collapsed"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- ComboBox -->
    <Style TargetType="ComboBoxItem">
      <Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="Padding" Value="10,7"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBoxItem">
            <Border x:Name="bd" Background="Transparent" CornerRadius="8" Padding="{TemplateBinding Padding}" Margin="0,1">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsSelected" Value="True"><Setter TargetName="bd" Property="Background" Value="#0FFFFFFF"/></Trigger>
              <Trigger Property="IsHighlighted" Value="True"><Setter TargetName="bd" Property="Background" Value="#1AFFFFFF"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ComboBox">
      <Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="Height" Value="32"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBox">
            <Grid>
              <ToggleButton Focusable="False" ClickMode="Press" IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}">
                <ToggleButton.Template>
                  <ControlTemplate TargetType="ToggleButton">
                    <Border x:Name="b" Background="#0FFFFFFF" BorderBrush="#17FFFFFF" BorderThickness="1" CornerRadius="8">
                      <TextBlock Text="&#xE70D;" FontFamily="{StaticResource Icons}" FontSize="10" Foreground="#C5C5C5" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,11,0"/>
                    </Border>
                    <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#17FFFFFF"/></Trigger></ControlTemplate.Triggers>
                  </ControlTemplate>
                </ToggleButton.Template>
              </ToggleButton>
              <ContentPresenter IsHitTestVisible="False" Content="{TemplateBinding SelectionBoxItem}" ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}" Margin="11,0,30,0" VerticalAlignment="Center" HorizontalAlignment="Left"/>
              <Popup IsOpen="{TemplateBinding IsDropDownOpen}" Placement="Bottom" AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
                <Border Background="#2C2C2C" BorderBrush="#26FFFFFF" BorderThickness="1" CornerRadius="8" Padding="4" Margin="0,4,0,0" MaxHeight="320"
                        MinWidth="{Binding ActualWidth, RelativeSource={RelativeSource TemplatedParent}}">
                  <ScrollViewer VerticalScrollBarVisibility="Auto"><ItemsPresenter/></ScrollViewer>
                </Border>
              </Popup>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- ProgressBar fina -->
    <Style TargetType="ProgressBar">
      <Setter Property="Height" Value="4"/><Setter Property="Background" Value="#1FFFFFFF"/><Setter Property="Foreground" Value="__ACC__"/>
      <Setter Property="BorderThickness" Value="0"/><Setter Property="Maximum" Value="100"/><Setter Property="Margin" Value="0,10,0,8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ProgressBar">
            <Grid>
              <Border x:Name="PART_Track" Background="{TemplateBinding Background}" CornerRadius="2"/>
              <Border x:Name="PART_Indicator" Background="{TemplateBinding Foreground}" CornerRadius="2" HorizontalAlignment="Left"/>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Barras de rolagem finas -->
    <ControlTemplate x:Key="VScroll" TargetType="ScrollBar">
      <Track x:Name="PART_Track" IsDirectionReversed="True">
        <Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border Background="#5CFFFFFF" CornerRadius="3" Margin="2,2"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb>
      </Track>
    </ControlTemplate>
    <ControlTemplate x:Key="HScroll" TargetType="ScrollBar">
      <Track x:Name="PART_Track" IsDirectionReversed="False">
        <Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border Background="#5CFFFFFF" CornerRadius="3" Margin="2,2"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb>
      </Track>
    </ControlTemplate>
    <Style TargetType="ScrollBar">
      <Setter Property="Background" Value="Transparent"/><Setter Property="Width" Value="10"/><Setter Property="MinWidth" Value="10"/><Setter Property="Template" Value="{StaticResource VScroll}"/>
      <Style.Triggers>
        <Trigger Property="Orientation" Value="Horizontal">
          <Setter Property="Width" Value="Auto"/><Setter Property="MinWidth" Value="0"/><Setter Property="Height" Value="10"/><Setter Property="MinHeight" Value="10"/><Setter Property="Template" Value="{StaticResource HScroll}"/>
        </Trigger>
      </Style.Triggers>
    </Style>
    <!-- Listas -->
    <Style TargetType="ListView"><Setter Property="Background" Value="#26000000"/><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="BorderBrush" Value="#12FFFFFF"/><Setter Property="BorderThickness" Value="1"/></Style>
    <Style TargetType="GridViewColumnHeader">
      <Setter Property="Foreground" Value="#C5C5C5"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="GridViewColumnHeader">
            <Border Background="#0AFFFFFF" BorderBrush="#12FFFFFF" BorderThickness="0,0,1,1" Padding="10,7"><ContentPresenter/></Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ListViewItem">
      <Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListViewItem">
            <Border x:Name="bd" Background="Transparent" Padding="0,4" CornerRadius="8" Margin="2,1">
              <GridViewRowPresenter Columns="{TemplateBinding GridView.ColumnCollection}" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Background" Value="#0FFFFFFF"/></Trigger>
              <Trigger Property="IsSelected" Value="True"><Setter TargetName="bd" Property="Background" Value="__ACCDIM__"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Menu lateral -->
    <Style x:Key="NavItem" TargetType="ListBoxItem">
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListBoxItem">
            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="10" Margin="8,1" Height="38">
              <Grid>
                <Border x:Name="pill" Width="3" Height="16" CornerRadius="2" Background="__ACC__" HorizontalAlignment="Left" Visibility="Collapsed"/>
                <ContentPresenter VerticalAlignment="Center" Margin="12,0,8,0"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Background" Value="#0FFFFFFF"/></Trigger>
              <Trigger Property="IsSelected" Value="True"><Setter TargetName="bd" Property="Background" Value="__ACCSEL__"/><Setter TargetName="pill" Property="Visibility" Value="Visible"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="NavHeader" TargetType="ListBoxItem">
      <Setter Property="IsEnabled" Value="False"/><Setter Property="Focusable" Value="False"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListBoxItem"><ContentPresenter Margin="18,14,8,4"/></ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ToolTip">
      <Setter Property="Background" Value="#2C2C2C"/><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="BorderBrush" Value="#26FFFFFF"/><Setter Property="Padding" Value="8,5"/>
    </Style>
  </Window.Resources>

  <Grid>
    <Grid.ColumnDefinitions><ColumnDefinition x:Name="colNav" Width="264"/><ColumnDefinition/></Grid.ColumnDefinitions>

    <!-- Fundo do vidro fosco: degradê azul-petróleo com manchas suaves (só nos temas de vidro) -->
    <Grid x:Name="gdFundo" Grid.ColumnSpan="2" Visibility="Collapsed" IsHitTestVisible="False" ClipToBounds="True">
      <Grid.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
          <GradientStop Color="__F1__" Offset="0"/><GradientStop Color="__F2__" Offset="0.38"/><GradientStop Color="__F3__" Offset="0.68"/><GradientStop Color="__F4__" Offset="1"/>
        </LinearGradientBrush>
      </Grid.Background>
      <Ellipse Width="820" Height="820" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="-260,-300,0,0">
        <Ellipse.Fill><RadialGradientBrush><GradientStop Color="__M1__" Offset="0"/><GradientStop Color="__M1T__" Offset="1"/></RadialGradientBrush></Ellipse.Fill>
      </Ellipse>
      <Ellipse Width="760" Height="760" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,-120,-280,0">
        <Ellipse.Fill><RadialGradientBrush><GradientStop Color="__M2__" Offset="0"/><GradientStop Color="__M2T__" Offset="1"/></RadialGradientBrush></Ellipse.Fill>
      </Ellipse>
      <Ellipse Width="900" Height="700" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="120,0,0,-360">
        <Ellipse.Fill><RadialGradientBrush><GradientStop Color="__M3__" Offset="0"/><GradientStop Color="__M3T__" Offset="1"/></RadialGradientBrush></Ellipse.Fill>
      </Ellipse>
      <!-- Neon: faixas de luz fixas (desenhadas uma vez, sem desfoque) -->
      <Viewbox x:Name="vbRaios" Stretch="Fill" Visibility="Collapsed">
        <Canvas Width="1600" Height="1000">
          <Path Data="M700,170 C1000,120 1250,40 1600,-10" StrokeThickness="1.6"><Path.Stroke><LinearGradientBrush StartPoint="0,0" EndPoint="1,0"><GradientStop Color="#003AA8FF" Offset="0"/><GradientStop Color="#8C5CC2FF" Offset="0.6"/><GradientStop Color="#003AA8FF" Offset="1"/></LinearGradientBrush></Path.Stroke></Path>
          <Path Data="M820,200 C1100,150 1350,90 1600,60" StrokeThickness="1"><Path.Stroke><LinearGradientBrush StartPoint="0,0" EndPoint="1,0"><GradientStop Color="#003AA8FF" Offset="0"/><GradientStop Color="#595CC2FF" Offset="0.6"/><GradientStop Color="#003AA8FF" Offset="1"/></LinearGradientBrush></Path.Stroke></Path>
          <Path Data="M1150,1000 C1300,900 1450,760 1600,700" StrokeThickness="1.2"><Path.Stroke><LinearGradientBrush StartPoint="0,0" EndPoint="1,0"><GradientStop Color="#003AA8FF" Offset="0"/><GradientStop Color="#4D5CC2FF" Offset="0.6"/><GradientStop Color="#003AA8FF" Offset="1"/></LinearGradientBrush></Path.Stroke></Path>
        </Canvas>
      </Viewbox>
    </Grid>

    <!-- Menu lateral -->
    <Border x:Name="bdNavCard" Margin="0" CornerRadius="18" Background="Transparent" BorderBrush="Transparent" BorderThickness="0">
    <DockPanel>
      <Grid DockPanel.Dock="Top" Margin="6,10,10,8">
        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
        <Button x:Name="btnMenu" Style="{StaticResource IconBtn}" Content="&#xE700;" ToolTip="Recolher / expandir menu" VerticalAlignment="Center"/>
        <StackPanel x:Name="spBrand" Grid.Column="1" Orientation="Horizontal" Margin="6,0,0,0" VerticalAlignment="Center">
          <Image x:Name="imgLogo" Width="30" Height="30" Margin="0,0,10,0"/>
          <StackPanel VerticalAlignment="Center">
            <TextBlock Text="ROdin" FontSize="18" FontWeight="SemiBold" FontFamily="Segoe UI Variable Display, Segoe UI"/>
            <TextBlock x:Name="tVersao" Text="versão" FontSize="11" Foreground="#C5C5C5"/>
          </StackPanel>
        </StackPanel>
      </Grid>
      <StackPanel x:Name="spFooter" DockPanel.Dock="Bottom" Margin="10,6,10,10">
        <Border Background="#1E1E22" CornerRadius="12" Padding="12,9" Margin="0,0,0,8">
          <DockPanel>
            <Ellipse Width="8" Height="8" Fill="#6CCB5F" VerticalAlignment="Center" Margin="0,0,10,0"/>
            <StackPanel>
              <TextBlock x:Name="tPcRodape" FontSize="12" FontWeight="SemiBold"/>
              <TextBlock x:Name="tPcRodapeSub" FontSize="11" Foreground="#9A9AA5"/>
            </StackPanel>
          </DockPanel>
        </Border>
        <TextBlock x:Name="lblAdmin" FontSize="10" Foreground="#9D9D9D" TextWrapping="Wrap"/>
      </StackPanel>
      <ListBox x:Name="Nav" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
    </DockPanel>
    </Border>

    <Grid Grid.Column="1">
      <Grid.RowDefinitions><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <Border x:Name="bdArea" Background="#1E1E22" BorderBrush="#26262C" BorderThickness="1" CornerRadius="18" Margin="0,0,8,8">
      <DockPanel>
      <!-- Barra de cima: busca (Ctrl K), claro/escuro e o PC -->
      <Border x:Name="bdTopo" DockPanel.Dock="Top" Margin="28,16,16,2" Background="#26262B" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="16" Padding="6,5,8,5">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="1000*" MaxWidth="620"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <Grid x:Name="gdNavBusca">
            <TextBox x:Name="tbNavBusca" Padding="36,8,76,8" BorderThickness="0" Background="Transparent" ToolTip="Filtra o menu enquanto você digita. Ctrl+K abre a busca completa (ferramentas e ações).">
              <TextBox.Template>
                <ControlTemplate TargetType="TextBox">
                  <Border x:Name="bdBusca" Background="Transparent" BorderBrush="Transparent" BorderThickness="0,0,0,2" Margin="6,0,6,0">
                    <ScrollViewer x:Name="PART_ContentHost" Margin="{TemplateBinding Padding}" VerticalAlignment="Center" Focusable="False"/>
                  </Border>
                  <ControlTemplate.Triggers>
                    <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="bdBusca" Property="BorderBrush" Value="__ACC__"/></Trigger>
                  </ControlTemplate.Triggers>
                </ControlTemplate>
              </TextBox.Template>
            </TextBox>
            <TextBlock Text="&#xE721;" FontFamily="{StaticResource Icons}" FontSize="14" Foreground="#9A9AA5" Margin="13,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
            <TextBlock x:Name="tNavBuscaDica" Text="Procurar ferramenta, página ou ação..." Foreground="#9A9AA5" Margin="38,0,80,0" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" IsHitTestVisible="False"/>
            <Border x:Name="bdCtrlK" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,8,0" Background="#2C2C32" CornerRadius="6" Padding="7,2" Cursor="Hand" ToolTip="Abrir a busca completa">
              <TextBlock Text="Ctrl K" FontSize="11" Foreground="#B9B9C2"/>
            </Border>
          </Grid>
          <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" HorizontalAlignment="Right" Margin="16,0,0,0">
            <Button x:Name="btnUpdTopo" Visibility="Collapsed" MinHeight="34" Padding="14,5" Margin="0,0,12,0" VerticalAlignment="Center" ToolTip="Ver o que mudou e atualizar o ROdin">
              <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE896;" FontFamily="{StaticResource Icons}" FontSize="13" VerticalAlignment="Center" Margin="0,1,8,0"/><TextBlock x:Name="tUpdTopo" Text="Atualizar" VerticalAlignment="Center"/></StackPanel>
            </Button>
            <Grid Width="38" Height="38" Margin="0,0,4,0" VerticalAlignment="Center">
              <Button x:Name="btnSino" Style="{StaticResource IconBtn}" Content="&#xEA8F;" ToolTip="Avisos" Width="38" Height="38"/>
              <Border x:Name="bdSinoNum" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,-3,-5,0" Background="#E5484D" CornerRadius="9" Padding="5,0" MinWidth="18" Height="18" IsHitTestVisible="False" Visibility="Collapsed" RenderTransformOrigin="0.5,0.5">
                <Border.RenderTransform><TransformGroup><ScaleTransform x:Name="scSino" ScaleX="1" ScaleY="1"/><TranslateTransform x:Name="ttSino"/></TransformGroup></Border.RenderTransform>
                <TextBlock x:Name="tSinoNum" Text="1" Foreground="White" FontSize="11" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Border>
            </Grid>
            <Button x:Name="btnTemaToggle" Style="{StaticResource IconBtn}" Content="&#xE706;" ToolTip="Alternar entre claro e escuro" Width="38" Height="38" VerticalAlignment="Center"/>
            <Border Width="1" Height="24" Background="#2E2E34" Margin="8,0,10,0" VerticalAlignment="Center"/>
            <Border Width="32" Height="32" CornerRadius="16" Background="__ACC__" VerticalAlignment="Center">
              <TextBlock x:Name="tTopIni" Text="R" Foreground="__ACCFG__" FontWeight="Bold" FontSize="12" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <StackPanel Margin="10,0,6,0" VerticalAlignment="Center">
              <TextBlock x:Name="tTopPc" FontWeight="SemiBold" FontSize="13"/>
              <TextBlock x:Name="tTopPcSub" FontSize="11" Foreground="#9A9AA5"/>
            </StackPanel>
          </StackPanel>
        </Grid>
      </Border>
      <Border x:Name="bdUpdate" DockPanel.Dock="Top" Visibility="Collapsed" Background="#1F60CDFF" BorderBrush="#5960CDFF" BorderThickness="1" CornerRadius="6" Margin="28,14,28,0" Padding="14,8">
        <DockPanel>
          <Button x:Name="btnUpdFechar" DockPanel.Dock="Right" Style="{StaticResource IconBtn}" Content="&#xE711;" FontSize="11"/>
          <Button x:Name="btnUpdNotes" DockPanel.Dock="Right" Content="O que mudou" Style="{StaticResource Ghost}" Margin="8,0,4,0"/>
          <Button x:Name="btnUpdBanner" DockPanel.Dock="Right" Content="Instalar e reabrir" Margin="8,0,0,0"/>
          <TextBlock x:Name="tUpdBanner" VerticalAlignment="Center" TextWrapping="Wrap"><Run Text="&#xE896;" FontFamily="{StaticResource Icons}" Foreground="__ACC__"/><Run x:Name="rUpdBanner" Text="  Nova versão do ROdin disponível."/></TextBlock>
        </DockPanel>
      </Border>
      <Border x:Name="bdUsb" DockPanel.Dock="Top" Visibility="Collapsed" Background="#1F6CCB5F" BorderBrush="#596CCB5F" BorderThickness="1" CornerRadius="6" Margin="28,14,28,0" Padding="14,8">
        <DockPanel>
          <Button x:Name="btnUsbFechar" DockPanel.Dock="Right" Style="{StaticResource IconBtn}" Content="&#xE711;" FontSize="11"/>
          <Button x:Name="btnUsbEjetar" DockPanel.Dock="Right" Content="Ejetar" Style="{StaticResource Ghost}" Margin="8,0,4,0"/>
          <Button x:Name="btnUsbBackup" DockPanel.Dock="Right" Content="Fazer backup" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
          <Button x:Name="btnUsbAbrir" DockPanel.Dock="Right" Content="Abrir" Margin="8,0,0,0"/>
          <TextBlock VerticalAlignment="Center" TextWrapping="Wrap"><Run Text="&#xE88E;" FontFamily="{StaticResource Icons}" Foreground="#6CCB5F"/><Run x:Name="rUsb" Text="  Dispositivo conectado."/></TextBlock>
        </DockPanel>
      </Border>
      <Grid x:Name="Pages">

        <!-- ===================== PAINEL ===================== -->
        <ScrollViewer x:Name="pPainel" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <DockPanel Margin="0,0,0,14">
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                <Button x:Name="btnPainelPers" Content="Personalizar" Style="{StaticResource Ghost}"/>
              </StackPanel>
              <StackPanel>
                <TextBlock x:Name="tPainelOla" Text="Painel" Style="{StaticResource H1}"/>
                <TextBlock x:Name="tPcName" Text="Monitoramento em tempo real" Style="{StaticResource Sub}"/>
              </StackPanel>
            </DockPanel>
            <Border x:Name="bdJogoAtivoP" Visibility="Collapsed" Style="{StaticResource Card}" Background="#146CCB5F" BorderBrush="#596CCB5F" BorderThickness="1"/>
            <Border x:Name="bdFaixa" Style="{StaticResource Card}" Padding="18,12">
              <StackPanel>
                <DockPanel>
                  <Viewbox DockPanel.Dock="Left" Width="60" Height="60" Margin="0,0,14,0" VerticalAlignment="Center">
                    <Grid Width="92" Height="92">
                      <Ellipse Width="76" Height="76" Stroke="#35353C" StrokeThickness="9"/>
                      <Path x:Name="pScoreArc" Stroke="#6CCB5F" StrokeThickness="9" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                      <TextBlock x:Name="tScore" Text="--" FontSize="28" FontWeight="Bold" FontFamily="Segoe UI Variable Display, Segoe UI" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Grid>
                  </Viewbox>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center" Margin="12,0,0,0">
                    <Button x:Name="btnFaixaVer" Content="Ver detalhes" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnAnalisar" Content="Analisar saúde" Margin="0"/>
                  </StackPanel>
                  <StackPanel VerticalAlignment="Center">
                    <WrapPanel>
                      <TextBlock x:Name="tFaixa" Text="Conferindo o PC..." FontSize="16" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,0,10,0"/>
                      <Border x:Name="bdNota" CornerRadius="10" Padding="10,1" VerticalAlignment="Center" Visibility="Collapsed" Background="#1F2F25"><TextBlock x:Name="tNota" FontSize="12" Foreground="#86EFAC"/></Border>
                    </WrapPanel>
                    <TextBlock x:Name="tFaixaSub" Style="{StaticResource Sub}" FontSize="12.5" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Grid x:Name="gFaixaDet" Visibility="Collapsed" Margin="0,14,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
                  <StackPanel Margin="0,0,14,0">
                    <TextBlock Text="Precisa de você" FontWeight="SemiBold" Margin="0,0,0,8"/>
                    <StackPanel x:Name="spAtencao"/>
                    <StackPanel x:Name="spLeitorTemp"/>
                  </StackPanel>
                  <StackPanel Grid.Column="1" Margin="14,0,0,0">
                    <TextBlock Text="Análise de saúde" FontWeight="SemiBold" Margin="0,0,0,4"/>
                    <TextBlock Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"><Run x:Name="tScoreLbl" Text="Nota de 0 a 100."/><Run Text=" "/><Run x:Name="tHist" Text="Nenhuma análise ainda."/></TextBlock>
                    <TextBlock x:Name="tIssues" Text="Clique em Analisar saúde para verificar disco, drivers, segurança e memória." Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,0"/>
                    <StackPanel x:Name="spIssues" Margin="0,6,0,0"/>
                  </StackPanel>
                </Grid>
              </StackPanel>
            </Border>
            <UniformGrid x:Name="ugGauges" Columns="3"/>
            <Border x:Name="bdAtalhos" Style="{StaticResource Card}" Padding="12,10">
              <UniformGrid x:Name="ugAtalhos" Columns="6" Margin="0,0,-8,-8"/>
            </Border>
            <Grid x:Name="gPnA" Tag="2.4">
              <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
              <Grid.ColumnDefinitions><ColumnDefinition Width="5*"/><ColumnDefinition Width="3*"/></Grid.ColumnDefinitions>
              <Grid x:Name="gPnEsq">
              <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
              <Grid.ColumnDefinitions><ColumnDefinition Width="4*"/><ColumnDefinition Width="5.6*"/></Grid.ColumnDefinitions>
              <Border x:Name="bdUso" Style="{StaticResource Card}">
                <DockPanel>
                  <DockPanel DockPanel.Dock="Top" Margin="0,0,0,8">
                    <WrapPanel DockPanel.Dock="Bottom" Margin="-6,4,0,0">
                      <Border Background="#1E1E22" CornerRadius="10" Padding="9,2" Margin="6,0,0,0"><TextBlock FontSize="11" Foreground="#C5C5C5"><Run Text="●" Foreground="__ACC__"/><Run Text=" Processador"/></TextBlock></Border><Border Background="#1E1E22" CornerRadius="10" Padding="9,2" Margin="6,0,0,0"><TextBlock FontSize="11" Foreground="#C5C5C5"><Run Text="●" Foreground="#6CCB5F"/><Run Text=" Placa de vídeo"/></TextBlock></Border><Border Background="#1E1E22" CornerRadius="10" Padding="9,2" Margin="6,0,0,0"><TextBlock FontSize="11" Foreground="#C5C5C5"><Run Text="●" Foreground="#FF99A4"/><Run x:Name="rLiveTemp" Text=" Temp. do processador"/></TextBlock></Border>
                    </WrapPanel>
                    <TextBlock Text="Uso nos últimos 2 minutos" Style="{StaticResource H2}" Margin="0" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                  </DockPanel>
                  <Canvas x:Name="cvLive" MinHeight="104" ClipToBounds="True"/>
                </DockPanel>
              </Border>
              <Border x:Name="bdTop" Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <DockPanel Margin="0,0,0,6">
                    <StackPanel DockPanel.Dock="Bottom" Orientation="Horizontal" Margin="0,8,0,0">
                      <Button x:Name="btnTopMem" Content="Memória" MinHeight="28" Padding="10,2" FontSize="12" Margin="0,0,6,0"/>
                      <Button x:Name="btnTopCpu" Content="Processador" MinHeight="28" Padding="10,2" FontSize="12" Margin="0,0,6,0"/>
                      <Button x:Name="btnTopDisco" Content="Disco" MinHeight="28" Padding="10,2" FontSize="12" Margin="0"/>
                    </StackPanel>
                    <TextBlock x:Name="tTopTitulo" Text="O que mais usa memória" Style="{StaticResource H2}" Margin="0" VerticalAlignment="Center" TextWrapping="Wrap"/>
                  </DockPanel>
                  <StackPanel x:Name="spTop"/>
                </StackPanel>
              </Border>
              </Grid>
              <Border x:Name="bdOutros" Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Discos, rede e monitor" Style="{StaticResource H2}" Margin="0,0,0,6"/>
                  <StackPanel x:Name="spSecDiscos"><StackPanel x:Name="spDrives"/><StackPanel x:Name="spTempOutros"/></StackPanel>
                  <StackPanel x:Name="spSecRede" Margin="0,6,0,0">
                    <DockPanel><TextBlock x:Name="tNet" DockPanel.Dock="Right" Text="--"/><TextBlock Text="Rede" Foreground="#C5C5C5"/></DockPanel>
                    <TextBlock Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" TextAlignment="Right"><Run x:Name="tNetInfo"/><Run Text="  "/><Run x:Name="tNetLink"/></TextBlock>
                  </StackPanel>
                  <StackPanel x:Name="spSecMon" Margin="0,6,0,0">
                    <DockPanel><TextBlock x:Name="tMonNome" DockPanel.Dock="Right" Text="--"/><TextBlock Text="Monitor" Foreground="#C5C5C5"/></DockPanel>
                    <TextBlock x:Name="tMonInfo" Style="{StaticResource Sub}" FontSize="12" TextAlignment="Right" TextWrapping="Wrap"/>
                    <TextBlock x:Name="tMonHz" FontSize="12" TextAlignment="Right" TextWrapping="Wrap"/>
                  </StackPanel>
                  <WrapPanel Margin="0,10,0,-6">
                    <Button x:Name="btnDrivesDet" Content="Ver discos" Style="{StaticResource Ghost}" MinHeight="28" Padding="10,2" FontSize="12" Margin="0,0,6,6"/>
                    <Button x:Name="btnNetSpeed" Content="Testar internet" Style="{StaticResource Ghost}" MinHeight="28" Padding="10,2" FontSize="12" Margin="0,0,6,6"/>
                    <Button x:Name="btnMonGuia" Content="Guia do monitor" Style="{StaticResource Ghost}" MinHeight="28" Padding="10,2" FontSize="12" Margin="0,0,6,6"/>
                  </WrapPanel>
                </StackPanel>
              </Border>
            </Grid>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== MEU PC ===================== -->
        <ScrollViewer x:Name="pMeuPC" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <DockPanel Margin="0,0,0,14">
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                <Button x:Name="btnFichaCopiar" Content="Copiar" Style="{StaticResource Ghost}"/>
                <Button x:Name="btnRelatorio" Content="Salvar relatório" Style="{StaticResource Ghost}"/>
                <Button x:Name="btnInfo" Content="Ler de novo" Style="{StaticResource Ghost}"/>
              </StackPanel>
              <StackPanel>
                <TextBlock Text="Ficha do PC" Style="{StaticResource H1}"/>
                <TextBlock Text="O que tem dentro do seu computador, e o que dá para melhorar." Style="{StaticResource Sub}"/>
              </StackPanel>
            </DockPanel>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <WrapPanel x:Name="wpFichaSeg" DockPanel.Dock="Right" VerticalAlignment="Center" HorizontalAlignment="Right" MaxWidth="520"/>
                <Border Width="52" Height="52" CornerRadius="13" Background="#2660CDFF" Margin="0,0,14,0"><TextBlock Text="&#xE7F4;" FontFamily="{StaticResource Icons}" FontSize="24" Foreground="__ACC__" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                <StackPanel VerticalAlignment="Center">
                  <TextBlock x:Name="tFichaPc" Text="Lendo..." FontSize="19" FontWeight="Bold"/>
                  <TextBlock x:Name="tFichaWin" Style="{StaticResource Sub}" FontSize="12"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <UniformGrid x:Name="ugFicha" Columns="3"/>
            <Border x:Name="bdFichaMelhor" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="O que vale melhorar" Style="{StaticResource H2}" Margin="0,0,0,8"/>
                <StackPanel x:Name="spFichaAvisos"/>
              </StackPanel>
            </Border>
            <TextBox x:Name="txtInfo" Visibility="Collapsed"/>
            <ListView x:Name="lvDisks" Visibility="Collapsed"/>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== LIMPEZA ===================== -->
        <ScrollViewer x:Name="pLimpeza" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Limpeza" Style="{StaticResource H1}"/>
            <TextBlock Text="Remove temporários, caches e restos de atualização. Seus documentos não são tocados." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                  <Button x:Name="btnAnalisarLimpeza" Content="Analisar de novo" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnLimpar" Content="Limpar selecionados" FontSize="15" Padding="20,9" Margin="0"/>
                </StackPanel>
                <StackPanel DockPanel.Dock="Left" VerticalAlignment="Center" MinWidth="130">
                  <TextBlock Text="Dá para liberar agora" Style="{StaticResource Sub}" FontSize="12"/>
                  <TextBlock x:Name="tLimpTotal" Text="--" FontSize="30" FontWeight="Bold" Foreground="__ACC__"/>
                </StackPanel>
                <StackPanel VerticalAlignment="Center" Margin="22,0,22,0">
                  <TextBlock x:Name="tLimpezaRes" FontSize="13" TextWrapping="Wrap" Margin="0,0,0,6"/>
                  <Border Height="12" CornerRadius="6" Background="#2E2E34" ClipToBounds="True"><Grid x:Name="gLimpBar">
                    <Grid.ColumnDefinitions><ColumnDefinition Width="1*"/><ColumnDefinition Width="0*"/><ColumnDefinition Width="1*"/></Grid.ColumnDefinitions>
                    <Border Background="#4F8CFF" CornerRadius="6,0,0,6"/><Border Grid.Column="1" Background="#3DDC84"/>
                  </Grid></Border>
                  <TextBlock Style="{StaticResource Sub}" FontSize="12" Margin="0,5,0,0"><Run Text="●" Foreground="#4F8CFF"/><Run Text=" em uso   "/><Run Text="●" Foreground="#3DDC84"/><Run Text=" o que sai na limpeza"/></TextBlock>
                </StackPanel>
              </DockPanel>
            </Border>
            <Grid x:Name="gLpA" Tag="1">
              <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}" VerticalAlignment="Top">
                <StackPanel>
                  <StackPanel x:Name="spLimpSeg">
                    <DockPanel Margin="0,0,0,8"><TextBlock x:Name="tLimpSeg" DockPanel.Dock="Right" FontWeight="SemiBold" Foreground="#6CCB5F" VerticalAlignment="Center"/><TextBlock Text="Seguro limpar" Style="{StaticResource H2}" Margin="0"/></DockPanel>
                    <Border x:Name="li_temp" BorderBrush="#2A2A30" BorderThickness="0,1,0,0" Padding="0,9,0,9"><DockPanel>
                      <TextBlock x:Name="sz_temp" DockPanel.Dock="Right" Width="78" TextAlignment="Right" FontWeight="SemiBold" VerticalAlignment="Center" Text="--"/>
                      <Border x:Name="tg_temp" DockPanel.Dock="Right" Background="#1F2F25" CornerRadius="9" Padding="9,1" VerticalAlignment="Center" Margin="10,0,6,0"><TextBlock Text="seguro" Foreground="#86EFAC" FontSize="11.5"/></Border>
                      <CheckBox x:Name="cTemp" IsChecked="True" VerticalAlignment="Center" Margin="0"><StackPanel Margin="4,0,0,0"><TextBlock Text="Temporários do usuário" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock Text="Sobras dos programas com mais de 1 dia" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel></CheckBox>
                    </DockPanel></Border>
                    <Border x:Name="li_wintemp" BorderBrush="#2A2A30" BorderThickness="0,1,0,0" Padding="0,9,0,9"><DockPanel>
                      <TextBlock x:Name="sz_wintemp" DockPanel.Dock="Right" Width="78" TextAlignment="Right" FontWeight="SemiBold" VerticalAlignment="Center" Text="--"/>
                      <Border x:Name="tg_wintemp" DockPanel.Dock="Right" Background="#1F2F25" CornerRadius="9" Padding="9,1" VerticalAlignment="Center" Margin="10,0,6,0"><TextBlock Text="seguro" Foreground="#86EFAC" FontSize="11.5"/></Border>
                      <CheckBox x:Name="cWinTemp" IsChecked="True" VerticalAlignment="Center" Margin="0"><StackPanel Margin="4,0,0,0"><TextBlock Text="Temporários do Windows" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock Text="Sobras do sistema com mais de 1 dia" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel></CheckBox>
                    </DockPanel></Border>
                    <Border x:Name="li_wu" BorderBrush="#2A2A30" BorderThickness="0,1,0,0" Padding="0,9,0,9"><DockPanel>
                      <TextBlock x:Name="sz_wu" DockPanel.Dock="Right" Width="78" TextAlignment="Right" FontWeight="SemiBold" VerticalAlignment="Center" Text="--"/>
                      <Border x:Name="tg_wu" DockPanel.Dock="Right" Background="#1F2F25" CornerRadius="9" Padding="9,1" VerticalAlignment="Center" Margin="10,0,6,0"><TextBlock Text="seguro" Foreground="#86EFAC" FontSize="11.5"/></Border>
                      <CheckBox x:Name="cWU" IsChecked="True" VerticalAlignment="Center" Margin="0"><StackPanel Margin="4,0,0,0"><TextBlock Text="Cache do Windows Update" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock Text="Atualizações que já foram instaladas" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel></CheckBox>
                    </DockPanel></Border>
                    <Border x:Name="li_thumb" BorderBrush="#2A2A30" BorderThickness="0,1,0,0" Padding="0,9,0,9"><DockPanel>
                      <TextBlock x:Name="sz_thumb" DockPanel.Dock="Right" Width="78" TextAlignment="Right" FontWeight="SemiBold" VerticalAlignment="Center" Text="--"/>
                      <Border x:Name="tg_thumb" DockPanel.Dock="Right" Background="#1F2F25" CornerRadius="9" Padding="9,1" VerticalAlignment="Center" Margin="10,0,6,0"><TextBlock Text="seguro" Foreground="#86EFAC" FontSize="11.5"/></Border>
                      <CheckBox x:Name="cThumb" IsChecked="True" VerticalAlignment="Center" Margin="0"><StackPanel Margin="4,0,0,0"><TextBlock Text="Miniaturas" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock Text="O Windows refaz sozinho" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel></CheckBox>
                    </DockPanel></Border>
                    <Border x:Name="li_crash" BorderBrush="#2A2A30" BorderThickness="0,1,0,0" Padding="0,9,0,9"><DockPanel>
                      <TextBlock x:Name="sz_crash" DockPanel.Dock="Right" Width="78" TextAlignment="Right" FontWeight="SemiBold" VerticalAlignment="Center" Text="--"/>
                      <Border x:Name="tg_crash" DockPanel.Dock="Right" Background="#1F2F25" CornerRadius="9" Padding="9,1" VerticalAlignment="Center" Margin="10,0,6,0"><TextBlock Text="seguro" Foreground="#86EFAC" FontSize="11.5"/></Border>
                      <CheckBox x:Name="cCrash" IsChecked="True" VerticalAlignment="Center" Margin="0"><StackPanel Margin="4,0,0,0"><TextBlock Text="Relatórios de erro" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock Text="Registros antigos de falhas" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel></CheckBox>
                    </DockPanel></Border>
                  </StackPanel>
                </StackPanel>
              </Border>
              <Border x:Name="bdLimpConf" Grid.Column="1" Style="{StaticResource Card}" VerticalAlignment="Top">
                <StackPanel>
                  <StackPanel x:Name="spLimpConf">
                    <DockPanel Margin="0,0,0,8"><TextBlock DockPanel.Dock="Right" Text="você escolhe" Style="{StaticResource Sub}" FontSize="12" VerticalAlignment="Center"/><TextBlock Text="Confira antes" Style="{StaticResource H2}" Margin="0"/></DockPanel>
                    <Border x:Name="li_downloads" BorderBrush="#2A2A30" BorderThickness="0,1,0,0" Padding="0,9,0,9"><DockPanel>
                      <TextBlock x:Name="sz_downloads" DockPanel.Dock="Right" Width="78" TextAlignment="Right" FontWeight="SemiBold" VerticalAlignment="Center" Text="--"/>
                      <Border x:Name="tg_downloads" DockPanel.Dock="Right" Background="#3A2A1F" CornerRadius="9" Padding="9,1" VerticalAlignment="Center" Margin="10,0,6,0" Cursor="Hand"><TextBlock Text="ver a lista" Foreground="#F5B83D" FontSize="11.5"/></Border>
                      <CheckBox x:Name="cDown" IsChecked="False" VerticalAlignment="Center" Margin="0"><StackPanel Margin="4,0,0,0"><TextBlock Text="Instaladores antigos em Downloads" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock Text=".exe, .msi e .iso com mais de 30 dias" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel></CheckBox>
                    </DockPanel></Border>
                    <Border x:Name="li_lixeira" BorderBrush="#2A2A30" BorderThickness="0,1,0,0" Padding="0,9,0,9"><DockPanel>
                      <TextBlock x:Name="sz_lixeira" DockPanel.Dock="Right" Width="78" TextAlignment="Right" FontWeight="SemiBold" VerticalAlignment="Center" Text="--"/>
                      <Border x:Name="tg_lixeira" DockPanel.Dock="Right" Background="#3A2A1F" CornerRadius="9" Padding="9,1" VerticalAlignment="Center" Margin="10,0,6,0"><TextBlock Text="confira" Foreground="#F5B83D" FontSize="11.5"/></Border>
                      <CheckBox x:Name="cRecycle" IsChecked="False" VerticalAlignment="Center" Margin="0"><StackPanel Margin="4,0,0,0"><TextBlock Text="Lixeira" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock Text="Depois de limpar não dá para recuperar" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel></CheckBox>
                    </DockPanel></Border>
                    <Border x:Name="li_shader" BorderBrush="#2A2A30" BorderThickness="0,1,0,0" Padding="0,9,0,9"><DockPanel>
                      <TextBlock x:Name="sz_shader" DockPanel.Dock="Right" Width="78" TextAlignment="Right" FontWeight="SemiBold" VerticalAlignment="Center" Text="--"/>
                      <Border x:Name="tg_shader" DockPanel.Dock="Right" Background="#3A2A1F" CornerRadius="9" Padding="9,1" VerticalAlignment="Center" Margin="10,0,6,0"><TextBlock Text="pesa 1 vez" Foreground="#F5B83D" FontSize="11.5"/></Border>
                      <CheckBox x:Name="cShader" IsChecked="False" VerticalAlignment="Center" Margin="0"><StackPanel Margin="4,0,0,0"><TextBlock Text="Cache de shaders" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock Text="Os jogos refazem; a 1ª partida engasga" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel></CheckBox>
                    </DockPanel></Border>
                    <Border x:Name="li_browser" BorderBrush="#2A2A30" BorderThickness="0,1,0,0" Padding="0,9,0,9"><DockPanel>
                      <TextBlock x:Name="sz_browser" DockPanel.Dock="Right" Width="78" TextAlignment="Right" FontWeight="SemiBold" VerticalAlignment="Center" Text="--"/>
                      <Border x:Name="tg_browser" DockPanel.Dock="Right" Background="#3A2A1F" CornerRadius="9" Padding="9,1" VerticalAlignment="Center" Margin="10,0,6,0"><TextBlock Text="feche antes" Foreground="#F5B83D" FontSize="11.5"/></Border>
                      <CheckBox x:Name="cBrowser" IsChecked="False" VerticalAlignment="Center" Margin="0"><StackPanel Margin="4,0,0,0"><TextBlock Text="Cache dos navegadores" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock Text="Senhas e favoritos ficam" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel></CheckBox>
                    </DockPanel></Border>
                    <Border x:Name="li_winold" BorderBrush="#2A2A30" BorderThickness="0,1,0,0" Padding="0,9,0,9"><DockPanel>
                      <TextBlock x:Name="sz_winold" DockPanel.Dock="Right" Width="78" TextAlignment="Right" FontWeight="SemiBold" VerticalAlignment="Center" Text="--"/>
                      <Border x:Name="tg_winold" DockPanel.Dock="Right" Background="#3A2A1F" CornerRadius="9" Padding="9,1" VerticalAlignment="Center" Margin="10,0,6,0"><TextBlock Text="sem volta" Foreground="#F5B83D" FontSize="11.5"/></Border>
                      <CheckBox x:Name="cWinOld" IsChecked="False" VerticalAlignment="Center" Margin="0"><StackPanel Margin="4,0,0,0"><TextBlock Text="Versão anterior do Windows" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/><TextBlock Text="Depois não dá para voltar para ela" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel></CheckBox>
                    </DockPanel></Border>
                  </StackPanel>
                </StackPanel>
              </Border>
            </Grid>
            <TextBlock x:Name="tLimpVazios" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="2,-2,0,10" Visibility="Collapsed"/>
            <UniformGrid x:Name="ugLimpExtra" Columns="3">
                <Border Style="{StaticResource Card}">
                  <StackPanel>
                    <TextBlock Text="Já liberado com o ROdin" Style="{StaticResource H2}"/>
                    <TextBlock x:Name="tLimpHistTot" Text="0 KB" FontSize="28" FontWeight="Bold" Foreground="#6CCB5F"/>
                    <TextBlock x:Name="tLimpHistInfo" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/>
                  </StackPanel>
                </Border>
                <Border Style="{StaticResource Card}">
                  <StackPanel>
                    <TextBlock Text="Limpeza profunda" Style="{StaticResource H2}"/>
                    <TextBlock Text="Remove versões antigas de atualizações do Windows. Leva de 5 a 15 minutos." Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,0,0,8"/>
                    <WrapPanel Margin="0,0,0,-6">
                      <Button x:Name="btnDismVer" Content="Ver quanto libera" Style="{StaticResource Ghost}" Margin="0,0,8,6"/>
                      <Button x:Name="btnDismClean" Content="Fazer agora" Style="{StaticResource Ghost}" Margin="0,0,8,6"/>
                    </WrapPanel>
                  </StackPanel>
                </Border>
                <Border Style="{StaticResource Card}">
                  <StackPanel>
                    <DockPanel><Border x:Name="bdLimpAuto" DockPanel.Dock="Right" CornerRadius="9" Padding="9,1" VerticalAlignment="Center" Background="#1E1E22"><TextBlock x:Name="tLimpAuto" FontSize="11.5" Foreground="#C5C5C5"/></Border><TextBlock Text="Automática" Style="{StaticResource H2}" Margin="0"/></DockPanel>
                    <TextBlock x:Name="tLimpAutoInfo" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,8"/>
                    <Button x:Name="btnLimpAuto" Content="Configurar" Style="{StaticResource Ghost}" HorizontalAlignment="Left" Margin="0"/>
                  </StackPanel>
                </Border>
            </UniformGrid>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== OTIMIZAR ===================== -->
        <ScrollViewer x:Name="pOtimizar" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <DockPanel Margin="0,0,0,14">
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" Visibility="Collapsed">
                <Button x:Name="btnOtzJogos" Content="Jogos"/>
                <Button x:Name="btnOtzSistema" Content="Sistema" Style="{StaticResource Ghost}"/>
              </StackPanel>
              <StackPanel>
                <TextBlock Text="Central de jogos" Style="{StaticResource H1}"/>
                <TextBlock x:Name="tOtzSub" Text="Escolha um jogo para ver o que está certo, o que pode melhorar e por quê." Style="{StaticResource Sub}"/>
              </StackPanel>
            </DockPanel>
            <StackPanel x:Name="spOtzSistema">
              <Border Style="{StaticResource Card}">
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="btnMedir" Content="Medir antes e depois" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnAplicarRec" Content="Aplicar recomendados"/>
                  </StackPanel>
                  <StackPanel>
                    <TextBlock x:Name="tOtzResumo" Text="--" FontSize="20" FontWeight="SemiBold"/>
                    <TextBlock x:Name="tOtzHw" Style="{StaticResource Sub}" FontSize="12"/>
                  </StackPanel>
                </DockPanel>
              </Border>
              <Border x:Name="bdReinicio" Visibility="Collapsed" Background="#1FFCE100" BorderBrush="#59FCE100" BorderThickness="1" CornerRadius="6" Margin="0,0,0,8" Padding="14,8">
                <DockPanel>
                  <Button x:Name="btnReiniciar" DockPanel.Dock="Right" Content="Reiniciar agora" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBlock VerticalAlignment="Center" TextWrapping="Wrap"><Run Text="&#xE72C;" FontFamily="{StaticResource Icons}" Foreground="#FCE100"/><Run x:Name="rReinicio" Text="  Reinicie o PC para concluir."/></TextBlock>
                </DockPanel>
              </Border>
              <StackPanel x:Name="spTweaks"/>
              <DockPanel Margin="0,2,0,0">
                <Button x:Name="btnDesfazerTudo" DockPanel.Dock="Right" Content="Desfazer tudo" Style="{StaticResource Ghost}" Foreground="#FF99A4" Margin="0"/>
                <Button x:Name="btnCentralDesfazer" DockPanel.Dock="Right" Content="Central Desfazer" Style="{StaticResource Ghost}" Margin="0,0,8,0"/>
                <TextBlock/>
              </DockPanel>
            </StackPanel>
            <StackPanel x:Name="spOtzLoad" Visibility="Collapsed"/>
            <StackPanel x:Name="spOtzJogos" Visibility="Collapsed">
              <Border x:Name="bdJogoAtivoJ" Visibility="Collapsed" Style="{StaticResource Card}" Background="#146CCB5F" BorderBrush="#596CCB5F" BorderThickness="1"/>
              <StackPanel x:Name="spCjLista">
                <DockPanel Margin="0,0,12,14">
                  <Button x:Name="btnJogoAdd" DockPanel.Dock="Right" Content="Adicionar jogo" Style="{StaticResource Ghost}" Margin="8,0,0,0" VerticalAlignment="Top"/>
                  <Button x:Name="btnJogosScan" DockPanel.Dock="Right" Content="Procurar de novo" Style="{StaticResource Ghost}" Margin="8,0,0,0" VerticalAlignment="Top"/>
                  <Grid DockPanel.Dock="Left" Width="220" Margin="0,0,12,0" VerticalAlignment="Top">
                    <TextBox x:Name="tbCjBusca" MinHeight="34" VerticalContentAlignment="Center"/>
                    <TextBlock x:Name="tCjBusca" Text="Procurar jogo..." Foreground="#9A9AA5" IsHitTestVisible="False" VerticalAlignment="Center" Margin="12,0,0,0"/>
                  </Grid>
                  <WrapPanel x:Name="wpCjFontes" VerticalAlignment="Center"/>
                </DockPanel>
                <TextBlock x:Name="tJogosQtd" Style="{StaticResource Sub}" Margin="0,0,0,12" Text="Procurando jogos..."/>
                <UniformGrid x:Name="ugCjGrade" Columns="4"/>
              </StackPanel>
              <StackPanel x:Name="spCjJogo" Visibility="Collapsed">
                <StackPanel x:Name="spCjTopo"/>
                <StackPanel x:Name="spJogo"/>
              </StackPanel>
            </StackPanel>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== INICIALIZAÇÃO ===================== -->
        <ScrollViewer x:Name="pInicializacao" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Inicialização" Style="{StaticResource H1}"/>
            <TextBlock Text="O que o Windows demora, o que os seus programas demoram, e o que dá para tirar do caminho." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Grid x:Name="gdInBoot">
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}" VerticalAlignment="Top"><StackPanel>
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" MaxWidth="250" Margin="12,0,0,0">
                    <StackPanel x:Name="spBtSelo"/>
                    <TextBlock x:Name="tBootInfo" Style="{StaticResource Sub}" FontSize="12.5" TextAlignment="Right" TextWrapping="Wrap" Margin="0,6,0,0"/>
                  </StackPanel>
                  <StackPanel>
                    <TextBlock Text="Último boot medido" Style="{StaticResource Sub}"/>
                    <TextBlock x:Name="tBoot" Text="--" FontSize="38" FontWeight="Bold" FontFamily="Segoe UI Variable Display, Segoe UI"/>
                  </StackPanel>
                </DockPanel>
                <Grid x:Name="gdBtBarra" Height="34" Margin="0,10,0,0" Visibility="Collapsed"/>
                <TextBlock x:Name="tBtLegenda" Style="{StaticResource Sub}" FontSize="12.5" TextWrapping="Wrap" Margin="0,8,0,0" Visibility="Collapsed" Text="Windows: até aparecer a área de trabalho. Seus programas: da área de trabalho até o PC sossegar."/>
                <Viewbox StretchDirection="DownOnly" HorizontalAlignment="Left" Margin="0,14,0,0"><Canvas x:Name="cvBoot" Height="212" ClipToBounds="False"/></Viewbox>
              </StackPanel></Border>
              <StackPanel Grid.Column="1">
                <Border x:Name="bdBootAntigo" Width="420" Style="{StaticResource Card}" BorderBrush="#5A4A1F" Visibility="Collapsed"><StackPanel>
                  <TextBlock x:Name="tBootDiagTit" Foreground="#F5B83D" FontSize="16" FontWeight="SemiBold" TextWrapping="Wrap"/>
                  <TextBlock x:Name="tBootDiagTxt" Style="{StaticResource Sub}" FontSize="13" TextWrapping="Wrap" Margin="0,4,0,6"/>
                  <StackPanel x:Name="spBootDiag" Margin="0,0,0,10"/>
                  <WrapPanel><Button x:Name="btnBootCorrigir" Content="Reiniciar e medir" Margin="0,0,8,0"/><Button x:Name="btnBootDepois" Content="Agora não" Style="{StaticResource Ghost}" Margin="0"/></WrapPanel>
                </StackPanel></Border>
              </StackPanel>
            </Grid>
            <Border x:Name="bdInAtrasos" Style="{StaticResource Card}"><StackPanel x:Name="spBtAtrasos"/></Border>
            <Border x:Name="bdInResumo" Style="{StaticResource Card}" Padding="18,10">
              <DockPanel>
                <StackPanel x:Name="spInBotoes" DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center" Margin="12,0,0,-8">
                  <Button x:Name="btnStartupSug" Content="Aplicar sugestões"/>
                  <Button x:Name="btnStartupLimpar" Content="Remover quebradas" Style="{StaticResource Ghost}" Margin="0,0,0,8"/>
                </StackPanel>
                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                  <StackPanel Margin="0,0,26,0"><TextBlock x:Name="tStartupAtivos" Text="--" FontSize="22" FontWeight="Bold"/><TextBlock Text="abrem com o Windows" Style="{StaticResource Sub}" FontSize="12"/></StackPanel>
                  <StackPanel Margin="0,0,26,0"><TextBlock x:Name="tStartupAlto" Text="--" FontSize="22" FontWeight="Bold" Foreground="#F5B83D"/><TextBlock Text="atrasaram o boot" Style="{StaticResource Sub}" FontSize="12"/></StackPanel>
                  <StackPanel Margin="0,0,26,0"><TextBlock x:Name="tStartupQuebr" Text="--" FontSize="22" FontWeight="Bold"/><TextBlock Text="entradas quebradas" Style="{StaticResource Sub}" FontSize="12"/></StackPanel>
                </StackPanel>
                <TextBlock x:Name="tStartupResumo" Style="{StaticResource Sub}" FontSize="12.5" TextWrapping="Wrap" VerticalAlignment="Center"/>
              </DockPanel>
            </Border>
            <Border x:Name="bdInProgs" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Programas que abrem com o Windows" Style="{StaticResource H2}" Margin="0"/>
                <TextBlock Text="Clique em um programa para ver de onde ele abre e quem assina." Style="{StaticResource Sub}" FontSize="13" Margin="0,2,0,10"/>
                <DockPanel Margin="0,0,0,8">
                  <Button x:Name="btnStartupRefresh" DockPanel.Dock="Right" Content="Atualizar" Style="{StaticResource Ghost}" Margin="8,0,0,0" VerticalAlignment="Center"/>
                  <WrapPanel>
                    <Grid Width="250" Margin="0,2,10,2"><TextBox x:Name="tbInBusca" Padding="12,7" FontSize="13.5"/><TextBlock x:Name="tInBuscaDica" Text="Procurar..." Style="{StaticResource Sub}" FontSize="13.5" Margin="15,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/></Grid>
                    <StackPanel x:Name="spStartupFiltro" Orientation="Horizontal" VerticalAlignment="Center"/>
                  </WrapPanel>
                </DockPanel>
                <ScrollViewer x:Name="svInLista" VerticalScrollBarVisibility="Auto"><StackPanel x:Name="spInLista"/></ScrollViewer>
                <DockPanel Margin="0,12,0,0">
                  <Button x:Name="btnInStore" DockPanel.Dock="Right" Content="Ver no Windows" Style="{StaticResource Ghost}" Margin="12,0,0,0"/>
                  <TextBlock Style="{StaticResource Sub}" FontSize="12.5" TextWrapping="Wrap" VerticalAlignment="Center" Text="App da Microsoft Store só entra na lista depois de ser aberto pela primeira vez. O Windows mostra os mesmos em Aplicativos, Inicialização."/>
                </DockPanel>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== PROGRAMAS ===================== -->
        <Grid x:Name="pProgramas" Visibility="Collapsed">
          <DockPanel>
            <Border x:Name="bdProgFila" DockPanel.Dock="Bottom" Visibility="Collapsed" Background="#26262B" BorderBrush="#3A3A42" BorderThickness="1" CornerRadius="14" Margin="28,0,28,10" Padding="16,10">
              <StackPanel>
                <DockPanel Margin="0,0,0,6">
                  <Button x:Name="btnProgFilaFechar" DockPanel.Dock="Right" Content="Fechar" Style="{StaticResource Ghost}" Margin="0" MinHeight="26" Padding="10,2" FontSize="12"/>
                  <TextBlock x:Name="tProgFila" FontWeight="SemiBold" VerticalAlignment="Center"/>
                </DockPanel>
                <StackPanel x:Name="spProgFila"/>
              </StackPanel>
            </Border>
            <Border x:Name="bdProgSel" DockPanel.Dock="Bottom" Visibility="Collapsed" Background="#26262B" BorderBrush="__ACC__" BorderThickness="1" CornerRadius="14" Margin="28,0,28,14" Padding="16,10">
              <DockPanel>
                <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                  <Button x:Name="btnProgSelKit" Content="Salvar como kit" Style="{StaticResource Ghost}" Margin="0,0,8,0"/>
                  <Button x:Name="btnProgSelLimpar" Content="Limpar seleção" Style="{StaticResource Ghost}" Margin="0,0,8,0"/>
                  <Button x:Name="btnProgSelInstalar" Content="Instalar" Margin="0" Padding="22,8"/>
                </StackPanel>
                <StackPanel VerticalAlignment="Center" Margin="0,0,12,0">
                  <TextBlock x:Name="tProgSelN" FontWeight="SemiBold"/>
                  <TextBlock x:Name="tProgSelNomes" Style="{StaticResource Sub}" FontSize="12" TextWrapping="NoWrap" TextTrimming="CharacterEllipsis"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <ScrollViewer x:Name="svProgramas" VerticalScrollBarVisibility="Auto">
              <StackPanel Margin="28,24,16,12">
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="btnVerAtualizacoes" Content="Ver atualizações" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnAtualizarTodos" Content="Atualizar todos" Style="{StaticResource Ghost}"/>
                  </StackPanel>
                  <StackPanel>
                    <TextBlock Text="Programas" Style="{StaticResource H1}"/>
                    <TextBlock Text="Instale com um clique, direto da fonte oficial, sem anúncios e sem programas extras escondidos." Style="{StaticResource Sub}"/>
                  </StackPanel>
                </DockPanel>
                <Grid MaxWidth="700" Margin="0,18,0,10">
                  <TextBox x:Name="tbProgBusca" FontSize="16" Padding="44,12,110,12"/>
                  <TextBlock Text="&#xE721;" FontFamily="{StaticResource Icons}" FontSize="16" Foreground="#9A9AA5" Margin="16,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
                  <TextBlock x:Name="tProgBuscaDica" Text="Qual programa você procura?" FontSize="16" Foreground="#9A9AA5" Margin="46,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
                  <Button x:Name="btnProgBuscar" Content="Buscar" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,7,0"/>
                </Grid>
                <WrapPanel x:Name="wpProgChips" HorizontalAlignment="Center" Margin="0,0,0,6"/>
                <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,0,0,18">
                  <TextBlock x:Name="tInstStatus" FontSize="13" VerticalAlignment="Center"/>
                  <Button x:Name="btnChecarInst" Content="verificar de novo" Style="{StaticResource IconBtn}" FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="12" Foreground="__ACC__" Margin="8,0,0,0"/>
                </StackPanel>
                <StackPanel x:Name="spProgHome">
                  <Border x:Name="bdKitsBarra" Background="#26262B" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="14" Padding="16,10" Cursor="Hand">
                    <DockPanel>
                      <TextBlock x:Name="tKitsMostrar" DockPanel.Dock="Right" VerticalAlignment="Center" Foreground="#B9B9C2" Margin="12,0,0,0"/>
                      <Border Width="38" Height="38" CornerRadius="11" Background="#2660CDFF" Margin="0,0,12,0" VerticalAlignment="Center">
                        <TextBlock Text="&#xE719;" FontFamily="{StaticResource Icons}" FontSize="18" Foreground="__ACC__" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                      </Border>
                      <StackPanel VerticalAlignment="Center" Margin="0,0,16,0">
                        <TextBlock Text="Kits prontos" FontSize="15" FontWeight="SemiBold"/>
                        <TextBlock Text="vários programas de uma vez" Style="{StaticResource Sub}" FontSize="12"/>
                      </StackPanel>
                      <WrapPanel x:Name="wpKitChips" VerticalAlignment="Center"/>
                    </DockPanel>
                  </Border>
                  <WrapPanel x:Name="wpKits" Visibility="Collapsed" Margin="0,12,0,0"/>
                  <TextBlock Text="Categorias" FontSize="18" FontWeight="SemiBold" Margin="0,22,0,12"/>
                  <WrapPanel x:Name="wpProgCats"/>
                </StackPanel>
                <StackPanel x:Name="spProgLista" Visibility="Collapsed">
                  <DockPanel Margin="0,4,0,14">
                    <Button x:Name="btnProgVoltar" DockPanel.Dock="Left" Style="{StaticResource Ghost}" VerticalAlignment="Center" Margin="0,0,14,0"><TextBlock><Run Text="&#xE72B;" FontFamily="{StaticResource Icons}"/><Run Text="  Início"/></TextBlock></Button>
                    <Border DockPanel.Dock="Right" Background="#1E1E22" CornerRadius="10" Padding="3" VerticalAlignment="Center"><StackPanel x:Name="spProgFiltro" Orientation="Horizontal"/></Border>
                    <StackPanel VerticalAlignment="Center">
                      <TextBlock x:Name="tProgListaTit" FontSize="22" FontWeight="Bold"/>
                      <TextBlock x:Name="tProgListaSub" Style="{StaticResource Sub}"/>
                    </StackPanel>
                  </DockPanel>
                  <WrapPanel x:Name="wpProgLista"/>
                  <StackPanel x:Name="spProgWinget" Visibility="Collapsed" Margin="0,14,0,0">
                    <TextBlock Text="Encontrados no winget" FontSize="16" FontWeight="SemiBold" Margin="0,0,0,2"/>
                    <TextBlock x:Name="tProgWingetSub" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,10"/>
                    <WrapPanel x:Name="wpProgWinget"/>
                  </StackPanel>
                  <Border x:Name="bdProgNada" Visibility="Collapsed" Style="{StaticResource Card}" HorizontalAlignment="Left" MaxWidth="580">
                    <StackPanel>
                      <TextBlock x:Name="tProgNada" FontSize="16" FontWeight="SemiBold" TextWrapping="Wrap"/>
                      <TextBlock Text="Confira a digitação ou busque pelo que o programa faz, como “editor de vídeo”, “pdf” ou “compactar”." Style="{StaticResource Sub}" Margin="0,4,0,12"/>
                      <Button x:Name="btnProgSite" Content="Procurar o site oficial no navegador" Style="{StaticResource Ghost}" HorizontalAlignment="Left"/>
                    </StackPanel>
                  </Border>
                </StackPanel>
              </StackPanel>
            </ScrollViewer>
          </DockPanel>
        </Grid>

        <!-- ===================== DRIVERS ===================== -->
        <Grid x:Name="pDrivers" Visibility="Collapsed">
          <DockPanel>
            <Border x:Name="bdDrvBar" DockPanel.Dock="Bottom" Visibility="Collapsed" Background="#26262B" BorderBrush="__ACC__" BorderThickness="1" CornerRadius="14" Margin="28,0,28,14" Padding="16,10">
              <DockPanel>
                <StackPanel x:Name="spDrvBarBtns" DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                  <Button x:Name="btnDrvLimpar" Content="Limpar seleção" Style="{StaticResource Ghost}" Margin="0,0,8,0"/>
                  <Button x:Name="btnDrvInstalar" Content="Baixar e instalar" Margin="0" Padding="22,8"/>
                </StackPanel>
                <StackPanel VerticalAlignment="Center" Margin="0,0,12,0">
                  <TextBlock x:Name="tDrvBar" FontWeight="SemiBold"/>
                  <TextBlock x:Name="tDrvBarSub" Style="{StaticResource Sub}" FontSize="12" Text="Um ponto de restauração é criado antes de instalar."/>
                  <ProgressBar x:Name="pbDrvGeral" Height="6" Margin="0,6,0,0" Visibility="Collapsed"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <ScrollViewer x:Name="svDrivers" VerticalScrollBarVisibility="Auto">
              <StackPanel Margin="28,24,16,12">
                <DockPanel Margin="0,0,0,14">
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                    <TextBlock x:Name="tDrvVerificado" Style="{StaticResource Sub}" FontSize="12" VerticalAlignment="Center" Margin="0,0,10,8"/>
                    <Button x:Name="btnDrvBackup2" Content="Backup dos drivers" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnDrvProcurar" Style="{StaticResource Ghost}"><TextBlock><Run Text="&#xE72C;" FontFamily="{StaticResource Icons}"/><Run Text="  Procurar de novo"/></TextBlock></Button>
                  </StackPanel>
                  <StackPanel>
                    <TextBlock Text="Drivers" Style="{StaticResource H1}"/>
                    <TextBlock Text="Drivers oficiais da marca para este computador e para as impressoras conectadas." Style="{StaticResource Sub}"/>
                  </StackPanel>
                </DockPanel>
                <Border x:Name="bdDrvPc" Style="{StaticResource Card}">
                  <DockPanel>
                    <Border x:Name="bdDrvFerr" DockPanel.Dock="Right" Background="#1E1E22" CornerRadius="12" Padding="14,12" MaxWidth="360" VerticalAlignment="Center" Margin="16,0,0,0">
                      <StackPanel>
                        <TextBlock x:Name="tDrvFerr" FontWeight="SemiBold" TextWrapping="Wrap"/>
                        <TextBlock x:Name="tDrvFerrSub" Style="{StaticResource Sub}" FontSize="12" Margin="0,4,0,0"/>
                        <Button x:Name="btnDrvFerr" Style="{StaticResource Ghost}" HorizontalAlignment="Left" Margin="0,10,0,0" Visibility="Collapsed"/>
                      </StackPanel>
                    </Border>
                    <Border Width="64" Height="64" CornerRadius="18" Background="#2E3B82F6" Margin="0,0,18,0" VerticalAlignment="Center">
                      <TextBlock x:Name="tDrvTipoIcone" Text="&#xE7F8;" FontFamily="{StaticResource Icons}" FontSize="30" Foreground="#3B82F6" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Border>
                    <StackPanel VerticalAlignment="Center">
                      <TextBlock x:Name="tDrvTipo" Style="{StaticResource Sub}" FontSize="12" Text="Este computador"/>
                      <TextBlock x:Name="tDrvModelo" Text="Identificando..." FontSize="20" FontWeight="Bold" TextWrapping="Wrap" Margin="0,2,0,6"/>
                      <WrapPanel x:Name="wpDrvChips"/>
                    </StackPanel>
                  </DockPanel>
                </Border>
                <WrapPanel x:Name="wpDrvFiltros" Margin="0,0,0,4"/>
                <TextBlock x:Name="tDrvStatus" Style="{StaticResource Sub}" Margin="0,4,0,12"/>
                <Border x:Name="bdDrvRestore" Visibility="Collapsed" Background="#1F2F25" BorderBrush="#2E4A36" BorderThickness="1" CornerRadius="14" Padding="16,12" Margin="0,0,12,12">
                  <TextBlock x:Name="tDrvRestore" TextWrapping="Wrap"/>
                </Border>
                <Border x:Name="bdDrvReiniciar" Visibility="Collapsed" Background="#2E2A1A" BorderBrush="#5A4A1F" BorderThickness="1" CornerRadius="14" Padding="16,12" Margin="0,0,12,12">
                  <DockPanel>
                    <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                      <Button x:Name="btnDrvDepois" Content="Depois" Style="{StaticResource Ghost}" Margin="0,0,8,0"/>
                      <Button x:Name="btnDrvReiniciar" Content="Reiniciar agora" Margin="0"/>
                    </StackPanel>
                    <TextBlock Text="&#xE72C;" FontFamily="{StaticResource Icons}" FontSize="20" Foreground="#F5B83D" VerticalAlignment="Center" Margin="0,0,14,0"/>
                    <StackPanel VerticalAlignment="Center">
                      <TextBlock Text="Reinicie para concluir" FontWeight="SemiBold"/>
                      <TextBlock x:Name="tDrvReiniciar" Style="{StaticResource Sub}" FontSize="13"/>
                    </StackPanel>
                  </DockPanel>
                </Border>
                <StackPanel x:Name="spDrvBlocos"/>
                <Border x:Name="bdDrvEmDia" Visibility="Collapsed" Style="{StaticResource Card}" Padding="24,40">
                  <StackPanel HorizontalAlignment="Center">
                    <Border Width="92" Height="92" CornerRadius="46" Background="#226CCB5F" BorderBrush="#666CCB5F" BorderThickness="2" HorizontalAlignment="Center">
                      <TextBlock Text="&#xE73E;" FontFamily="{StaticResource Icons}" FontSize="40" Foreground="#6CCB5F" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Border>
                    <TextBlock Text="Todos os drivers estão em dia" FontSize="24" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,14,0,4"/>
                    <TextBlock x:Name="tDrvEmDia" Style="{StaticResource Sub}" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap"/>
                  </StackPanel>
                </Border>
                <Border x:Name="bdDrvMais" Style="{StaticResource Card}" Margin="0,4,12,12">
                  <StackPanel>
                    <TextBlock Text="Mais ferramentas de driver" Style="{StaticResource H2}"/>
                    <TextBlock Text="Dispositivos com problema, backup dos drivers e driver da placa de vídeo." Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,8"/>
                    <WrapPanel>
                      <Button x:Name="btnDrvScan" Content="Procurar dispositivos com problema"/>
                      <Button x:Name="btnDrvWU" Content="Drivers pelo Windows Update" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnDrvGpu" Content="Site do driver da placa de vídeo" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnDrvBackup" Content="Backup de todos os drivers" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnNvCheck" Content="Verificar driver NVIDIA novo"/>
                      <Button x:Name="btnNvAbrir" Content="Página do driver" Style="{StaticResource Ghost}"/>
                    </WrapPanel>
                    <TextBlock x:Name="tNv" Style="{StaticResource Sub}" FontSize="13" Margin="0,0,0,8"/>
                    <ListView x:Name="lvDrivers" Height="180">
                      <ListView.View><GridView>
                        <GridViewColumn Header="Dispositivo" Width="340" DisplayMemberBinding="{Binding Nome}"/>
                        <GridViewColumn Header="Classe" Width="140" DisplayMemberBinding="{Binding Classe}"/>
                        <GridViewColumn Header="Problema" Width="300" DisplayMemberBinding="{Binding Problema}"/>
                      </GridView></ListView.View>
                    </ListView>
                    <DockPanel Margin="0,14,0,6">
                      <Button x:Name="btnDrvVoltar" DockPanel.Dock="Right" Content="Voltar ao anterior" Style="{StaticResource Danger}" Margin="8,0,0,0"/>
                      <TextBlock Text="Histórico de drivers instalados pelo ROdin" FontWeight="SemiBold" VerticalAlignment="Center"/>
                    </DockPanel>
                    <ListView x:Name="lvDrvHist" Height="110">
                      <ListView.View><GridView>
                        <GridViewColumn Header="Data" Width="110" DisplayMemberBinding="{Binding Data}"/>
                        <GridViewColumn Header="Dispositivo" Width="300" DisplayMemberBinding="{Binding Nome}"/>
                        <GridViewColumn Header="Antes" Width="140" DisplayMemberBinding="{Binding VerDe}"/>
                        <GridViewColumn Header="Instalado" Width="260" DisplayMemberBinding="{Binding VerPara}"/>
                      </GridView></ListView.View>
                    </ListView>
                    <TextBlock Text="Voltar ao anterior remove o driver novo e o Windows volta a usar o que estava antes. Pode pedir para reiniciar." Style="{StaticResource Sub}" FontSize="11" Margin="0,4,0,0" TextWrapping="Wrap"/>
                  </StackPanel>
                </Border>
                <TextBlock Text="Só são instalados drivers oficiais e assinados, do Windows Update (enviados pelos fabricantes). O que não tem como baixar automaticamente abre direto na página de suporte da marca." Style="{StaticResource Sub}" FontSize="12" Margin="0,4,12,0"/>
              </StackPanel>
            </ScrollViewer>
          </DockPanel>
        </Grid>

        <!-- ===================== PENDRIVE ROdin ===================== -->
        <ScrollViewer x:Name="pPendrive" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <DockPanel Margin="0,0,0,14">
              <Border x:Name="bdPenSelo" DockPanel.Dock="Right" Visibility="Collapsed" Background="#1F60CDFF" BorderBrush="#6660CDFF" BorderThickness="1" CornerRadius="10" Padding="12,6" VerticalAlignment="Center">
                <TextBlock x:Name="tPenSelo" Foreground="__ACC__" FontWeight="SemiBold" FontSize="13"/>
              </Border>
              <StackPanel>
                <TextBlock x:Name="tPenTitulo" Text="Pendrive ROdin" Style="{StaticResource H1}"/>
                <TextBlock x:Name="tPenSub" Style="{StaticResource Sub}"/>
              </StackPanel>
            </DockPanel>

            <!-- Criar pendrive (ROdin instalado) -->
            <StackPanel x:Name="spPenCriar">
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Criar pendrive ROdin" Style="{StaticResource H2}"/>
                  <TextBlock Text="Copia o ROdin para um pendrive para usar em qualquer computador, sem instalar nada. O Windows não abre programas sozinho ao espetar o pendrive; ele aparece com o nome e o ícone do ROdin, e o atalho ROdin abre o sistema." Style="{StaticResource Sub}" Margin="0,0,0,12"/>
                  <Grid Margin="0,0,0,12">
                    <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
                    <Border Background="#0DFFFFFF" CornerRadius="8" Padding="10,8" Margin="0,0,6,0"><TextBlock TextWrapping="Wrap" FontSize="12"><Run Text="1" FontWeight="Bold" FontSize="16"/><Run Text="  Conecte o pendrive e escolha ele abaixo"/></TextBlock></Border>
                    <Border Grid.Column="1" Background="#0DFFFFFF" CornerRadius="8" Padding="10,8" Margin="0,0,6,0"><TextBlock TextWrapping="Wrap" FontSize="12"><Run Text="2" FontWeight="Bold" FontSize="16"/><Run Text="  Marque se quer levar os motores"/></TextBlock></Border>
                    <Border Grid.Column="2" Background="#0DFFFFFF" CornerRadius="8" Padding="10,8"><TextBlock TextWrapping="Wrap" FontSize="12"><Run Text="3" FontWeight="Bold" FontSize="16"/><Run Text="  Clique em Criar e, no outro PC, abra ROdin.lnk no pendrive"/></TextBlock></Border>
                  </Grid>
                  <DockPanel Margin="0,0,0,10">
                    <Button x:Name="btnPenAtualizarLista" DockPanel.Dock="Right" Content="Atualizar" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                    <TextBlock Text="Pendrive" FontWeight="SemiBold" VerticalAlignment="Center" Width="90"/>
                    <ComboBox x:Name="cbPenDrive"/>
                  </DockPanel>
                  <CheckBox x:Name="chkPenMotores" Content="Levar os motores portáteis (FFmpeg, yt-dlp, aria2 e ADB, cerca de 360 MB)" IsChecked="True" Margin="0,0,0,6"/>
                  <CheckBox x:Name="chkPenNome" Content="Mudar o nome do pendrive para ROdin" IsChecked="True" Margin="0,0,0,12"/>
                  <TextBlock Text="Nada no pendrive é apagado. Uma pasta ROdin antiga é substituída pela versão atual." Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,10"/>
                  <StackPanel Orientation="Horizontal">
                    <Button x:Name="btnPenCriar" Content="Criar pendrive" Padding="22,8"/>
                    <Button x:Name="btnPenAbrir" Content="Abrir pendrive" Style="{StaticResource Ghost}" Visibility="Collapsed"/>
                    <Button x:Name="btnPenEjetar" Content="Ejetar com segurança" Style="{StaticResource Ghost}"/>
                  </StackPanel>
                  <ProgressBar x:Name="pbPen" Height="6" Margin="0,10,0,0" Visibility="Collapsed"/>
                  <TextBlock x:Name="tPenStatus" Style="{StaticResource Sub}" FontSize="12" Margin="0,6,0,0"/>
                </StackPanel>
              </Border>
            </StackPanel>

            <!-- Modo portátil -->
            <StackPanel x:Name="spPenPort" Visibility="Collapsed">
              <Border Style="{StaticResource Card}">
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="btnPenDiag" Content="Diagnóstico completo"/>
                    <Button x:Name="btnPenPainel" Content="Abrir o ROdin" Style="{StaticResource Ghost}"/>
                  </StackPanel>
                  <Border Width="60" Height="60" CornerRadius="16" Background="#2E3B82F6" Margin="0,0,18,0" VerticalAlignment="Center">
                    <TextBlock x:Name="tPenPcIcone" Text="&#xE7F8;" FontFamily="{StaticResource Icons}" FontSize="28" Foreground="#3B82F6" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <StackPanel VerticalAlignment="Center">
                    <TextBlock Text="Este computador" Style="{StaticResource Sub}" FontSize="12"/>
                    <TextBlock x:Name="tPenPc" FontSize="20" FontWeight="Bold" TextWrapping="Wrap"/>
                    <TextBlock x:Name="tPenPcSub" Style="{StaticResource Sub}" FontSize="13"/>
                  </StackPanel>
                </DockPanel>
              </Border>
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
                <Border Style="{StaticResource Card}" Margin="0,0,12,12">
                  <StackPanel>
                    <DockPanel Margin="0,0,0,8"><TextBlock x:Name="tPenMotUso" DockPanel.Dock="Right" Style="{StaticResource Sub}" FontSize="12" VerticalAlignment="Center"/><TextBlock Text="Motores no pendrive" Style="{StaticResource H2}" Margin="0"/></DockPanel>
                    <StackPanel x:Name="spPenMotores"/>
                    <Button x:Name="btnPenBaixar" Content="Baixar os que faltam para o pendrive" Style="{StaticResource Ghost}" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                    <TextBlock Text="Nada é instalado no computador. ImageMagick, LibreOffice, qpdf e Ghostscript não têm versão portátil oficial: se precisar deles, o ROdin oferece instalar neste PC." Style="{StaticResource Sub}" FontSize="12" Margin="0,6,0,0"/>
                  </StackPanel>
                </Border>
                <StackPanel Grid.Column="1">
                  <Border Style="{StaticResource Card}">
                    <StackPanel>
                      <TextBlock Text="PCs atendidos com este pendrive" Style="{StaticResource H2}"/>
                      <StackPanel x:Name="spPenPCs"/>
                    </StackPanel>
                  </Border>
                  <Border Style="{StaticResource Card}">
                    <StackPanel>
                      <DockPanel>
                        <CheckBox x:Name="chkPenVigia" DockPanel.Dock="Right" Style="{StaticResource Switch}" VerticalAlignment="Center" Margin="12,0,0,0"/>
                        <StackPanel>
                          <TextBlock Text="Abrir sozinho neste PC" FontWeight="SemiBold"/>
                          <TextBlock Text="Só para PCs seus: instala um pequeno vigia que abre o ROdin quando este pendrive for espetado." Style="{StaticResource Sub}" FontSize="12"/>
                        </StackPanel>
                      </DockPanel>
                      <TextBlock x:Name="tPenVigia" Style="{StaticResource Sub}" FontSize="12" Margin="0,8,0,0"/>
                    </StackPanel>
                  </Border>
                </StackPanel>
              </Grid>
              <Border Background="#1F2F25" BorderBrush="#2E4A36" BorderThickness="1" CornerRadius="12" Padding="14,10" Margin="0,0,12,12">
                <TextBlock Text="Ao fechar, o ROdin apaga os arquivos temporários deste PC. Depois é só remover o pendrive com segurança." TextWrapping="Wrap"/>
              </Border>
            </StackPanel>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== DESINSTALADOR ===================== -->
        <ScrollViewer x:Name="pDesinstalar" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Desinstalador" Style="{StaticResource H1}"/>
            <TextBlock Text="Desinstale vários programas de uma vez e remova apps pré-instalados do Windows." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border x:Name="bdDesProgs" Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel Margin="0,0,0,8">
                  <TextBlock Text="Buscar:" VerticalAlignment="Center" Margin="0,0,8,0"/>
                  <Button x:Name="btnDesinstalar" DockPanel.Dock="Right" Content="Desinstalar selecionados" Style="{StaticResource Danger}" Margin="8,0,0,0"/>
                  <Button x:Name="btnRecarregarProg" DockPanel.Dock="Right" Content="Recarregar" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBox x:Name="txtBusca"/>
                </DockPanel>
                <ListView x:Name="lvProgs" Height="330" SelectionMode="Extended">
                  <ListView.View><GridView>
                    <GridViewColumn Header="" Width="38"><GridViewColumn.CellTemplate><DataTemplate><Image Source="{Binding Icone}" Width="20" Height="20" RenderOptions.BitmapScalingMode="HighQuality"/></DataTemplate></GridViewColumn.CellTemplate></GridViewColumn>
                    <GridViewColumn Header="Nome" Width="360" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Editor" Width="220" DisplayMemberBinding="{Binding Editor}"/>
                    <GridViewColumn Header="Versão" Width="120" DisplayMemberBinding="{Binding Versao}"/>
                    <GridViewColumn Header="Tamanho" Width="90" DisplayMemberBinding="{Binding Tamanho}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
            <Border x:Name="bdDesApps" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Apps pré-instalados (bloatware)" Style="{StaticResource H2}"/>
                <TextBlock Text="Só aparecem os que estão instalados. Todos podem ser reinstalados depois pela Microsoft Store." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <DockPanel>
                  <CheckBox x:Name="chkBloatTodos" DockPanel.Dock="Right" Content="Remover também para novos usuários do PC" VerticalAlignment="Center" ToolTip="Tira da instalação padrão do Windows: o app não volta quando alguém cria outra conta."/>
                  <StackPanel Orientation="Horizontal">
                    <Button x:Name="btnCarregarBloat" Content="Procurar" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnBloatRec" Content="Marcar os recomendados" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnRemoverBloat" Content="Remover marcados" Style="{StaticResource Danger}"/>
                  </StackPanel>
                </DockPanel>
                <ListView x:Name="lvBloat" Height="260" SelectionMode="Single">
                  <ListView.View><GridView>
                    <GridViewColumn Header="" Width="40"><GridViewColumn.CellTemplate><DataTemplate><CheckBox IsChecked="{Binding Marcado, Mode=TwoWay}" Tag="{Binding}"/></DataTemplate></GridViewColumn.CellTemplate></GridViewColumn>
                    <GridViewColumn Header="App" Width="220" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Recomendação" Width="330"><GridViewColumn.CellTemplate><DataTemplate><Border CornerRadius="8" Padding="8,1" Background="{Binding RecFundo}" HorizontalAlignment="Left"><TextBlock Text="{Binding Rec}" Foreground="{Binding RecCor}" FontSize="12"/></Border></DataTemplate></GridViewColumn.CellTemplate></GridViewColumn>
                    <GridViewColumn Header="Pacote" Width="300" DisplayMemberBinding="{Binding Pacote}"/>
                  </GridView></ListView.View>
                </ListView>
                <TextBlock x:Name="tBloatRes" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,0"/>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== REPARO ===================== -->
        <ScrollViewer x:Name="pReparo" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Reparo e segurança" Style="{StaticResource H1}"/>
            <TextBlock Text="Segurança do PC e ferramentas oficiais do Windows para consertar problemas." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border x:Name="bdRepSeg" Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
                    <Button x:Name="btnScanRapido" Content="Verificação rápida de vírus"/>
                    <Button x:Name="btnScanCompleto" Content="Completa" Style="{StaticResource Ghost}"/>
                  </StackPanel>
                  <TextBlock Text="Segurança" Style="{StaticResource H2}"/>
                </DockPanel>
                <UniformGrid x:Name="ugSeguranca" Columns="4" Margin="0,6,0,0"/>
                <TextBlock x:Name="tSeguranca" Style="{StaticResource Sub}" FontSize="12" Margin="0,8,0,0" TextWrapping="Wrap"/>
              </StackPanel>
            </Border>
            <Border x:Name="bdRepWin" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Reparar o Windows" Style="{StaticResource H2}"/>
                <TextBlock Text="Passe o mouse em cada botão para ver quando usar e quanto demora." Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnReparoCompleto" Content="Reparo completo (DISM + SFC)" ToolTip="Quando usar: Windows travando, erros estranhos, apps do sistema não abrem. Demora: 20 a 40 minutos."/>
                  <Button x:Name="btnSfc" Content="Verificar arquivos (SFC)" Style="{StaticResource Ghost}" ToolTip="Quando usar: arquivos do Windows corrompidos. Demora: 10 a 20 minutos."/>
                  <Button x:Name="btnDism" Content="Reparar imagem (DISM)" Style="{StaticResource Ghost}" ToolTip="Quando usar: o SFC não consegue reparar. Baixa arquivos do Windows Update. Demora: 15 a 30 minutos."/>
                  <Button x:Name="btnChkdsk" Content="Verificar disco C: (chkdsk)" Style="{StaticResource Ghost}" ToolTip="Quando usar: arquivos somem ou dão erro ao abrir. Roda no próximo boot. Demora: 5 a 60 minutos."/>
                  <Button x:Name="btnIcones" Content="Reconstruir cache de ícones" Style="{StaticResource Ghost}" ToolTip="Quando usar: ícones em branco ou errados. Demora: menos de 1 minuto (o Explorer reinicia)."/>
                  <Button x:Name="btnResetWU" Content="Reparar Windows Update" Style="{StaticResource Ghost}" ToolTip="Quando usar: atualizações travadas ou com erro. Demora: 2 a 5 minutos."/>
                </WrapPanel>
                <StackPanel x:Name="spReparoProg" Visibility="Collapsed" Margin="0,8,0,0">
                  <DockPanel>
                    <TextBlock x:Name="tReparoPct" DockPanel.Dock="Right" FontWeight="SemiBold" Margin="8,0,0,0"/>
                    <TextBlock x:Name="tReparoEtapa" TextTrimming="CharacterEllipsis"/>
                  </DockPanel>
                  <ProgressBar x:Name="pbReparo" Height="8" Maximum="100" Margin="0,6,0,0"/>
                  <TextBlock x:Name="tReparoRes" Style="{StaticResource Sub}" FontSize="12.5" TextWrapping="Wrap" Margin="0,6,0,0"/>
                </StackPanel>
              </StackPanel>
            </Border>
            <Border x:Name="bdRepPontos" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Pontos de restauração" Style="{StaticResource H2}"/>
                <TextBlock Text="Crie um antes de mexer em drivers ou aplicar vários ajustes." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnCriarPonto" Content="Criar ponto agora"/>
                  <Button x:Name="btnListarPontos" Content="Listar pontos" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnRestaurar" Content="Abrir Restauração do Sistema" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnVoltarPonto" Content="Voltar para o selecionado" Style="{StaticResource Danger}"/>
                  <CheckBox x:Name="chkPontoSemanal" Content="Criar um sozinho toda semana" VerticalAlignment="Center" Margin="8,0,0,8"/>
                </WrapPanel>
                <ListView x:Name="lvPontos" Height="150">
                  <ListView.View><GridView>
                    <GridViewColumn Header="Nº" Width="60" DisplayMemberBinding="{Binding Num}"/>
                    <GridViewColumn Header="Data" Width="170" DisplayMemberBinding="{Binding Data}"/>
                    <GridViewColumn Header="Descrição" Width="460" DisplayMemberBinding="{Binding Desc}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== REDE E DRIVERS ===================== -->
        <ScrollViewer x:Name="pRede" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Rede e internet" Style="{StaticResource H1}"/>
            <TextBlock Text="Teste a velocidade da internet e descubra se um problema está no cabo/Wi-Fi, no roteador ou no provedor." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border x:Name="bdRedeVel" Style="{StaticResource Card}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="370"/><ColumnDefinition/></Grid.ColumnDefinitions>
                <Grid Width="360" Height="320" HorizontalAlignment="Left">
                  <Canvas x:Name="cvSpeed" Width="360" Height="320" Visibility="Collapsed"/>
                  <StackPanel x:Name="spSpeedVal" VerticalAlignment="Bottom" HorizontalAlignment="Center" Margin="0,0,0,18" Visibility="Collapsed">
                    <TextBlock x:Name="tSpeedVal" Text="0.00" FontSize="42" FontWeight="Light" FontFamily="Segoe UI Variable Display, Segoe UI" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="tSpeedUnit" Text="Mbps" Foreground="#C5C5C5" HorizontalAlignment="Center"/>
                  </StackPanel>
                  <Button x:Name="btnSpeed" Content="INICIAR" Width="150" Height="150" HorizontalAlignment="Center" VerticalAlignment="Center" Cursor="Hand">
                    <Button.Template>
                      <ControlTemplate TargetType="Button">
                        <Grid>
                          <Ellipse x:Name="e" Stroke="__ACC__" StrokeThickness="3" Fill="#0DFFFFFF"/>
                          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" TextElement.FontSize="22" TextElement.FontWeight="SemiBold" TextElement.Foreground="White"/>
                        </Grid>
                        <ControlTemplate.Triggers>
                          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="e" Property="Fill" Value="#26FFFFFF"/><Setter TargetName="e" Property="StrokeThickness" Value="5"/></Trigger>
                        </ControlTemplate.Triggers>
                      </ControlTemplate>
                    </Button.Template>
                  </Button>
                </Grid>
                <StackPanel Grid.Column="1" Margin="16,4,0,0">
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
                    <StackPanel>
                      <TextBlock><Run Text="&#xE896;" FontFamily="{StaticResource Icons}" Foreground="__ACC__"/><Run Text="  DOWNLOAD " FontWeight="SemiBold"/><Run Text="Mbps" Foreground="#C5C5C5"/></TextBlock>
                      <TextBlock x:Name="tSpDown" Text="—" FontSize="46" FontWeight="Light" FontFamily="Segoe UI Variable Display, Segoe UI"/>
                    </StackPanel>
                    <StackPanel Grid.Column="1">
                      <TextBlock><Run Text="&#xE898;" FontFamily="{StaticResource Icons}" Foreground="#D58CFF"/><Run Text="  UPLOAD " FontWeight="SemiBold"/><Run Text="Mbps" Foreground="#C5C5C5"/></TextBlock>
                      <TextBlock x:Name="tSpUp" Text="—" FontSize="46" FontWeight="Light" FontFamily="Segoe UI Variable Display, Segoe UI"/>
                    </StackPanel>
                  </Grid>
                  <TextBlock Margin="0,6,0,0" FontSize="15">
                    <Run Text="Ping ms   " Foreground="#C5C5C5"/>
                    <Run Text="&#xE9D9;" FontFamily="{StaticResource Icons}" Foreground="#FCE100"/><Run x:Name="rPingIdle" Text=" —     "/>
                    <Run Text="&#xE896;" FontFamily="{StaticResource Icons}" Foreground="__ACC__"/><Run x:Name="rPingDl" Text=" —     "/>
                    <Run Text="&#xE898;" FontFamily="{StaticResource Icons}" Foreground="#D58CFF"/><Run x:Name="rPingUl" Text=" —"/>
                  </TextBlock>
                  <TextBlock x:Name="tSpJitter" Text="Ping parado · durante o download · durante o upload" FontSize="11" Foreground="#9D9D9D" Margin="0,2,0,12"/>
                  <UniformGrid x:Name="ugQual" Columns="4" Margin="0,0,0,10"/>
                  <Border Height="1" Background="#17FFFFFF" Margin="0,4,0,10"/>
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
                    <Grid.RowDefinitions><RowDefinition/><RowDefinition/></Grid.RowDefinitions>
                    <TextBlock Text="&#xE77B;" FontFamily="{StaticResource Icons}" FontSize="20" Margin="0,2,10,10" VerticalAlignment="Top"/>
                    <StackPanel Grid.Column="1" Margin="0,0,12,10"><TextBlock x:Name="tSpIsp" Text="Provedor"/><TextBlock x:Name="tSpIp" Text="—" Foreground="#C5C5C5" FontSize="12"/></StackPanel>
                    <TextBlock Grid.Column="2" Text="&#xE968;" FontFamily="{StaticResource Icons}" FontSize="20" Margin="0,2,10,10" VerticalAlignment="Top"/>
                    <StackPanel Grid.Column="3" Margin="0,0,0,10"><TextBlock x:Name="tSpServer" Text="Servidor"/><TextBlock x:Name="tSpCity" Text="—" Foreground="#C5C5C5" FontSize="12"/></StackPanel>
                    <TextBlock Grid.Row="1" Text="&#xE8AB;" FontFamily="{StaticResource Icons}" FontSize="20" Margin="0,2,10,0" VerticalAlignment="Top"/>
                    <StackPanel Grid.Row="1" Grid.Column="1"><TextBlock Text="Conexões"/><TextBlock x:Name="tSpConn" Text="Múltiplas" Foreground="#C5C5C5" FontSize="12"/></StackPanel>
                    <StackPanel Grid.Row="1" Grid.Column="3">
                      <ComboBox x:Name="cbSpeedSrv" Width="250" HorizontalAlignment="Left" Margin="0,0,0,6">
                        <ComboBoxItem IsSelected="True">Cloudflare (sem instalar nada)</ComboBoxItem>
                        <ComboBoxItem>Speedtest Ookla (servidor da sua cidade)</ComboBoxItem>
                      </ComboBox>
                      <Button x:Name="btnSpeedCli" Content="Instalar Speedtest CLI" Style="{StaticResource Ghost}" HorizontalAlignment="Left" FontSize="12" Visibility="Collapsed"/>
                    </StackPanel>
                  </Grid>
                  <TextBlock x:Name="tSpNote" Style="{StaticResource Sub}" FontSize="12" Margin="0,8,0,0"/>
                  <DockPanel Margin="0,10,0,0">
                    <Button x:Name="btnBufferbloat" DockPanel.Dock="Right" Content="Testar estabilidade" Style="{StaticResource Ghost}" Margin="8,0,0,0" ToolTip="Mede o ping parado e durante um download (bufferbloat). É o que causa lag quando alguém usa a internet enquanto você joga."/>
                    <TextBlock x:Name="tBufferbloat" Style="{StaticResource Sub}" FontSize="12.5" TextWrapping="Wrap" VerticalAlignment="Center" Text="Nota de estabilidade: mede se o ping sobe quando a internet está sendo usada."/>
                  </DockPanel>
                  <TextBlock x:Name="tSpHist" FontFamily="Consolas" FontSize="11" Foreground="#9D9D9D" Margin="0,8,0,0"/>
                </StackPanel>
              </Grid>
            </Border>
            <Border x:Name="bdRedeProv" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Monitor do provedor" Style="{StaticResource H2}"/>
                <TextBlock Text="Testa a internet sozinho a cada hora (mesmo com o ROdin fechado) e monta um relatório para cobrar o provedor. Referência da Anatel para banda larga fixa: média mensal de pelo menos 80% do contratado e nunca abaixo de 40% em cada medição." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <CheckBox x:Name="chkMonitor" Content="Testar automaticamente a cada hora" VerticalAlignment="Center"/>
                  <TextBlock Text="Velocidade contratada:" VerticalAlignment="Center" Margin="8,0,6,8"/>
                  <TextBox x:Name="txtContratado" Width="70" Margin="0,0,4,8"/>
                  <TextBlock Text="Mbps" VerticalAlignment="Center" Margin="0,0,14,8"/>
                  <Button x:Name="btnRelProv" Content="Gerar relatório"/>
                </WrapPanel>
                <Border Background="#26000000" CornerRadius="8" Height="190" Padding="8" Margin="0,4,0,6">
                  <Canvas x:Name="cvMonitor" ClipToBounds="True"/>
                </Border>
                <TextBlock x:Name="tMonitor" FontFamily="Consolas" FontSize="12" Foreground="#C5C5C5" TextWrapping="Wrap"/>
              </StackPanel>
            </Border>
            <Border x:Name="bdRedeDiag" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Diagnóstico da conexão" Style="{StaticResource H2}"/>
                <WrapPanel>
                  <Button x:Name="btnTesteRede" Content="Testar conexão"/>
                  <Button x:Name="btnResetRede" Content="Reparar rede (winsock/IP/DNS)" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnDnsCf" Content="Usar DNS Cloudflare (1.1.1.1)" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnDnsAuto" Content="Voltar DNS automático" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <WrapPanel x:Name="wpRedeCaminho" Margin="0,6,0,6"/>
                <TextBlock x:Name="tRedeRes" FontFamily="Consolas" Style="{StaticResource Sub}" Foreground="#FFFFFF"/>
                <TextBlock x:Name="tWifi" Style="{StaticResource Sub}" FontSize="12" Margin="0,6,0,0" TextWrapping="Wrap"/>
              </StackPanel>
            </Border>
            <Border x:Name="bdRedeDns" Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="btnDnsTeste" DockPanel.Dock="Right" Content="Testar DNS" Margin="0"/>
                  <TextBlock Text="DNS mais rápido" Style="{StaticResource H2}"/>
                </DockPanel>
                <TextBlock Text="Mede quanto cada DNS demora para responder daqui e sugere o mais rápido. Dá para desfazer na Central Desfazer." Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,8"/>
                <StackPanel x:Name="spDnsRes"/>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== ANDROID ===================== -->
        <ScrollViewer x:Name="pAndroid" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <!-- Faixa de destaque (mesmo desenho no Celular e na TV) -->
            <Border x:Name="bdMobHero" CornerRadius="16" BorderThickness="1" BorderBrush="#665CA8FF" Height="170" Margin="0,0,12,12" ClipToBounds="True">
              <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="1,0"><GradientStop Color="#FF0A286E" Offset="0"/><GradientStop Color="#FF06163C" Offset="0.5"/><GradientStop Color="#FF1046B4" Offset="1"/></LinearGradientBrush></Border.Background>
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <Viewbox Grid.ColumnSpan="3" Stretch="Fill" IsHitTestVisible="False">
                  <Canvas Width="1400" Height="170">
                    <Path Data="M700,170 C900,120 1100,40 1400,20" StrokeThickness="2" Stroke="#805CC2FF"/>
                    <Path Data="M820,170 C1000,140 1200,80 1400,70" StrokeThickness="1.2" Stroke="#4D5CC2FF"/>
                  </Canvas>
                </Viewbox>
                <Image x:Name="imgMobHero" Height="164" Margin="6,0,0,0" Stretch="Uniform" VerticalAlignment="Center"/>
                <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="26,0,16,0">
                  <TextBlock x:Name="tMobHeroTit" Text="Seu celular sempre seguro!" FontSize="32" FontWeight="Bold" Foreground="#FFFFFFFE" FontFamily="Segoe UI Variable Display, Segoe UI" TextTrimming="CharacterEllipsis"/>
                  <TextBlock x:Name="tMobHeroSub" Text="Faça backup, gerencie seus dados e mantenha tudo sincronizado entre seu smartphone e o computador." FontSize="16" Foreground="#FFC3D2EA" TextWrapping="Wrap" Margin="0,6,0,0" MaxWidth="640" HorizontalAlignment="Left"/>
                </StackPanel>
                <Grid Grid.Column="2" Margin="0,14,24,14" MinWidth="190">
                  <Border x:Name="bdMobHeroChip" VerticalAlignment="Top" HorizontalAlignment="Right" CornerRadius="10" Padding="9,2" Background="#1F22C55E" BorderBrush="#5922C55E" BorderThickness="1">
                    <StackPanel Orientation="Horizontal"><Ellipse x:Name="elMobHeroChip" Width="7" Height="7" Fill="#FF22C55E" Margin="0,0,6,0" VerticalAlignment="Center"/><TextBlock x:Name="tMobHeroChip" Text="Nenhum celular ou tablet conectado" FontSize="12" Foreground="#FF4ADE80"/></StackPanel>
                  </Border>
                  <Button x:Name="btnMobSaibaMais" VerticalAlignment="Center" HorizontalAlignment="Right" Padding="22,10" FontSize="15" Margin="0,24,0,0" ToolTip="Como ligar a Depuração USB e conectar o celular">
                    <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE768;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Saiba mais"/></StackPanel>
                  </Button>
                </Grid>
              </Grid>
            </Border>
            <WrapPanel x:Name="wpMobAbas" Margin="0,0,0,12"/>
            <StackPanel x:Name="spApkMob"/>
            <StackPanel x:Name="spApkRel" Visibility="Collapsed"/>
            <UniformGrid x:Name="ugMobVisao" Columns="4" Margin="0,0,0,0"/>
            <StackPanel x:Name="spAnMob"/>
            <StackPanel x:Name="spRelogio" Visibility="Collapsed"/>
            <Border x:Name="bdMobAvisos" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <DockPanel Margin="0,0,0,8">
                  <Button x:Name="btnMobAvisosDeNovo" DockPanel.Dock="Right" Content="Procurar de novo" Style="{StaticResource Ghost}"/>
                  <Image x:Name="imgMobNuvem" Width="30" Height="26" Margin="0,0,12,0" VerticalAlignment="Center"/>
                  <TextBlock x:Name="tMobAvisosTit" Text="Avisos do celular" Style="{StaticResource H2}" FontSize="19" Margin="0" VerticalAlignment="Center"/>
                </DockPanel>
                <StackPanel x:Name="spMobAvisos"><TextBlock Text="Os avisos aparecem quando um celular estiver conectado: fotos sem backup, mídias repetidas e apps sem uso." Style="{StaticResource Sub}" TextWrapping="Wrap"/></StackPanel>
              </StackPanel>
            </Border>
            <Grid x:Name="gdMobBase">
              <Grid.ColumnDefinitions><ColumnDefinition Width="232"/><ColumnDefinition/><ColumnDefinition Width="340"/></Grid.ColumnDefinitions>
              <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
              <Border Style="{StaticResource Card}">
                <Grid VerticalAlignment="Center">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
                  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                  <Image x:Name="imgMobDev" Grid.ColumnSpan="2" Height="104" Stretch="Uniform" Margin="0,0,0,10" Opacity="0.45"/>
                  <StackPanel x:Name="spMobDevTxt" Grid.Row="1" Grid.ColumnSpan="2" VerticalAlignment="Center">
                  <TextBlock x:Name="tMobDevEstado" Text="Nenhum aparelho" FontSize="19" FontWeight="SemiBold" HorizontalAlignment="Center" Foreground="#9A9AA5"/>
                  <TextBlock x:Name="tMobDevNome" FontSize="14" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  <TextBlock x:Name="tMobDevSub" Style="{StaticResource Sub}" FontSize="12.5" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap"/>
                  <Button x:Name="btnMobDesconectar" Content="Procurar aparelhos" Style="{StaticResource Ghost}" HorizontalAlignment="Stretch" Margin="0,12,0,0"/>
                  </StackPanel>
                </Grid>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <DockPanel>
                    <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                      <Button x:Name="btnAdbBaixar" Content="Baixar ADB (Google)" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnAdbProcurar" Content="Procurar aparelhos"/>
                    </StackPanel>
                    <Border x:Name="bdMobConIc" Width="44" Height="44" CornerRadius="22" BorderThickness="2" BorderBrush="#9A9AA5" Margin="0,0,14,8" VerticalAlignment="Center">
                      <TextBlock x:Name="tMobConIc" Text="&#xE73E;" FontFamily="{StaticResource Icons}" FontSize="18" Foreground="#9A9AA5" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Border>
                    <StackPanel VerticalAlignment="Center" Margin="0,0,0,8">
                      <TextBlock Text="Conexão" Style="{StaticResource H2}" Margin="0"/>
                      <TextBlock x:Name="tAdbStatus" Text="ADB: verificando..." Style="{StaticResource Sub}" FontSize="12.5" TextWrapping="Wrap"/>
                    </StackPanel>
                  </DockPanel>
                  <StackPanel x:Name="spMobDevs" Margin="0,4,0,0"/>
                  <ComboBox x:Name="cbDev" Visibility="Collapsed"/>
                  <TextBlock x:Name="tMobDevsNota" Style="{StaticResource Sub}" FontSize="11.5" Margin="0,4,0,0" TextWrapping="Wrap"/>
                  <Border Height="1" Background="#2E2E34" Margin="0,12,0,14"/>
                  <StackPanel x:Name="spMobSalvos" Visibility="Collapsed">
                    <DockPanel Margin="0,0,0,10">
                      <CheckBox x:Name="chkMobAuto" DockPanel.Dock="Right" Content="Conectar sozinho ao abrir esta aba" VerticalAlignment="Center" Margin="12,0,0,0"/>
                      <StackPanel>
                        <TextBlock Text="Celulares e tablets salvos" Style="{StaticResource H2}" FontSize="15" Margin="0"/>
                        <TextBlock Text="Conecte sem digitar nada. Se a porta mudou, o ROdin procura a nova. Só precisa estar com a Depuração por Wi-Fi ligada no celular. Botão direito: renomear ou esquecer." Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/>
                      </StackPanel>
                    </DockPanel>
                    <WrapPanel x:Name="wpMobSalvos"/>
                    <TextBlock x:Name="tMobSalvosRes" FontSize="12.5" TextWrapping="Wrap" Visibility="Collapsed" Margin="0,0,0,4"/>
                    <Border Height="1" Background="#2E2E34" Margin="0,6,0,14"/>
                  </StackPanel>
                  <TextBlock x:Name="tMobNovoTit" Text="Conectar sem cabo (Android 11 ou mais novo)" Style="{StaticResource H2}"/>
                <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
                    <Border Background="#1E1E22" CornerRadius="12" Padding="14,12" Margin="0,0,6,0">
                      <StackPanel>
                        <TextBlock FontWeight="SemiBold" FontSize="14"><Run Text="Passo 1  " Foreground="__ACC__"/><Run Text="Parear (só na primeira vez)"/></TextBlock>
                        <TextBlock Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,8" Text="No celular: Opções do desenvolvedor › Depuração por Wi-Fi › Parear com código. Copie os dois campos da janela que abrir."/>
                        <WrapPanel>
                          <TextBlock Text="IP:porta de pareamento" VerticalAlignment="Center" Margin="0,0,6,8" FontSize="12.5"/>
                          <TextBox x:Name="txtPairIp" Width="160" Margin="0,0,8,8"/>
                          <StackPanel Orientation="Horizontal"><TextBlock Text="Código" VerticalAlignment="Center" Margin="0,0,6,8" FontSize="12.5"/><TextBox x:Name="txtWifiCode" Width="80" Margin="0,0,8,8"/></StackPanel>
                          <Button x:Name="btnPair" Content="Parear"/>
                        </WrapPanel>
                        <TextBlock x:Name="tPairRes" FontSize="12.5" TextWrapping="Wrap"/>
                      </StackPanel>
                    </Border>
                    <Border Grid.Column="1" Background="#1E1E22" CornerRadius="12" Padding="14,12" Margin="6,0,0,0">
                      <StackPanel>
                        <TextBlock FontWeight="SemiBold" FontSize="14"><Run Text="Passo 2  " Foreground="__ACC__"/><Run Text="Conectar"/></TextBlock>
                        <TextBlock Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,8" Text="O ROdin acha a porta sozinho depois de parear. Se não achar, copie o Endereço IP e porta da tela principal da Depuração por Wi-Fi (é outra porta, diferente da do pareamento)."/>
                        <WrapPanel>
                          <TextBlock Text="IP:porta" VerticalAlignment="Center" Margin="0,0,6,8" FontSize="12.5"/>
                          <TextBox x:Name="txtWifiIp" Width="160" Margin="0,0,8,8"/>
                          <Button x:Name="btnConnect" Content="Conectar"/>
                        </WrapPanel>
                        <TextBlock x:Name="tConnRes" FontSize="12.5" TextWrapping="Wrap"/>
                      </StackPanel>
                    </Border>
                  </Grid>
                </StackPanel>
              </Border>
              <Border Grid.Column="2" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Instalar APK" Style="{StaticResource H2}" Margin="0,0,0,2"/>
                  <TextBlock Text="Arquivo do PC para o celular" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,12"/>
                  <Grid>
                    <Rectangle RadiusX="14" RadiusY="14" Stroke="#4A4A52" StrokeThickness="1.5" StrokeDashArray="4 3"/>
                    <Grid x:Name="gdMobApk" Margin="18,20">
                      <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                      <TextBlock x:Name="tMobApkIc" Grid.ColumnSpan="2" Text="&#xE898;" FontFamily="{StaticResource Icons}" FontSize="30" HorizontalAlignment="Center" Foreground="#C8C8D0"/>
                      <TextBlock x:Name="tMobApkTxt" Grid.Row="1" Grid.ColumnSpan="2" TextWrapping="Wrap" Text="Arraste arquivos APK para a janela ou clique para selecionar." TextAlignment="Center" HorizontalAlignment="Center" Style="{StaticResource Sub}" Margin="0,10,0,16"/>
                      <Button x:Name="btnApk" Grid.Row="2" Grid.ColumnSpan="2" HorizontalAlignment="Stretch" Padding="16,10" Margin="0"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE8E5;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Escolher APK"/></StackPanel></Button>
                    </Grid>
                  </Grid>
                </StackPanel>
              </Border>
            </Grid>
            <Grid x:Name="gdMobGeral">
              <Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="2*"/></Grid.ColumnDefinitions>
              <StackPanel>
                <Border Style="{StaticResource Card}">
                  <StackPanel>
                    <DockPanel>
                      <Button x:Name="btnAndDiag" DockPanel.Dock="Right" Content="Fazer diagnóstico" VerticalAlignment="Center" Margin="12,0,0,0"/>
                      <Border x:Name="bdAndAnel" DockPanel.Dock="Left" Margin="0,0,16,0" Visibility="Collapsed"/>
                      <StackPanel VerticalAlignment="Center">
                        <TextBlock x:Name="tAndTit" Text="Diagnóstico" Style="{StaticResource H2}" Margin="0" TextWrapping="Wrap"/>
                        <TextBlock x:Name="tAndSub" Text="Conecte o celular e clique em Fazer diagnóstico." Style="{StaticResource Sub}" TextWrapping="Wrap"/>
                      </StackPanel>
                    </DockPanel>
                    <StackPanel x:Name="spAndItens" Margin="0,10,0,0"/>
                  </StackPanel>
                </Border>
                <Border x:Name="bdAndFazer" Style="{StaticResource Card}" Visibility="Collapsed">
                  <StackPanel>
                    <StackPanel x:Name="spAndFazer"/>
                    <TextBox x:Name="txtAndInfo" IsReadOnly="True" FontFamily="Consolas" Background="Transparent" BorderThickness="0" TextWrapping="Wrap" Margin="0,8,0,0" Visibility="Collapsed"/>
                  </StackPanel>
                </Border>
              </StackPanel>
              <StackPanel Grid.Column="1">
                <Border Style="{StaticResource Card}">
                  <StackPanel>
                    <TextBlock Text="Limpeza" Style="{StaticResource H2}"/>
                    <CheckBox x:Name="aCache" Content="Cache de todos os apps" IsChecked="True"/>
                    <CheckBox x:Name="aThumbs" Content="Miniaturas da galeria (.thumbnails)" IsChecked="True"/>
                    <CheckBox x:Name="aDataCache" Content="Caches em Android/data" IsChecked="True"/>
                    <CheckBox x:Name="aApk" Content="Instaladores .apk em Download"/>
                    <WrapPanel Margin="0,8,0,0">
                      <Button x:Name="btnAndLimpar" Content="Limpar"/>
                      <Button x:Name="btnAndGrandes" Content="Achar arquivos grandes" Style="{StaticResource Ghost}"/>
                    </WrapPanel>
                  </StackPanel>
                </Border>
                <Border Style="{StaticResource Card}">
                  <StackPanel>
                    <TextBlock Text="Otimizar e ferramentas" Style="{StaticResource H2}"/>
                    <WrapPanel>
                      <Button x:Name="btnAnim05" Content="Animações 0,5x (mais rápido)"/>
                      <Button x:Name="btnAnim1" Content="Animações normais" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnDexopt" Content="Otimizar apps (compilar)" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnKillBg" Content="Fechar apps em 2º plano" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnShot" Content="Print da tela" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnScrcpy" Content="Espelhar tela (scrcpy)" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnAndReboot" Content="Reiniciar celular" Style="{StaticResource Ghost}"/>
                    </WrapPanel>
                  </StackPanel>
                </Border>
              </StackPanel>
            </Grid>
            <StackPanel x:Name="gdMobBackup">
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Backup de fotos e WhatsApp" Style="{StaticResource H2}"/>
                  <CheckBox x:Name="mFotos" Content="Fotos e vídeos da câmera (DCIM/Camera)" IsChecked="True"/>
                  <CheckBox x:Name="mPrints" Content="Capturas de tela" IsChecked="True"/>
                  <CheckBox x:Name="mWhats" Content="Mídias do WhatsApp (fotos, vídeos, áudios, documentos)" IsChecked="True"/>
                  <TextBlock Text="Copia só o que ainda não está no PC. As conversas do WhatsApp ficam no backup do Google Drive do próprio app." Style="{StaticResource Sub}" FontSize="11" Margin="0,4,0,8"/>
                  <Button x:Name="btnMobBackup" Content="Copiar para o PC" HorizontalAlignment="Left"/>
                </StackPanel>
              </Border>
                <Border x:Name="bdMobProg" Style="{StaticResource Card}" Visibility="Collapsed">
                  <StackPanel>
                    <DockPanel>
                      <TextBlock x:Name="tMobDest" DockPanel.Dock="Right" Style="{StaticResource Sub}" FontSize="11" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" MaxWidth="280"/>
                      <TextBlock x:Name="tMobTitulo" Text="Copiando para o PC" Style="{StaticResource H2}" Margin="0"/>
                    </DockPanel>
                    <StackPanel Orientation="Horizontal" Margin="0,8,0,4">
                      <TextBlock x:Name="tMobPct" Text="0%" FontSize="34" FontWeight="SemiBold" Margin="0,0,12,0"/>
                      <TextBlock x:Name="tMobInfo" Style="{StaticResource Sub}" FontSize="12" VerticalAlignment="Center" TextWrapping="Wrap" MaxWidth="360"/>
                    </StackPanel>
                    <ProgressBar x:Name="pbMob" Height="8" Maximum="100"/>
                    <DockPanel Margin="0,6,0,0">
                      <TextBlock x:Name="tMobEta" DockPanel.Dock="Right" Style="{StaticResource Sub}" FontSize="12"/>
                      <TextBlock x:Name="tMobVel" Style="{StaticResource Sub}" FontSize="12"/>
                    </DockPanel>
                    <TextBlock x:Name="tMobAgora" Style="{StaticResource Sub}" FontSize="11" Margin="0,6,0,6" TextTrimming="CharacterEllipsis"/>
                    <StackPanel x:Name="spMobCats"/>
                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,8,0,0">
                      <Button x:Name="btnMobAbrir" Content="Abrir pasta" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnMobCancelar" Content="Cancelar" Style="{StaticResource Ghost}" Foreground="#FF99A4"/>
                    </StackPanel>
                  </StackPanel>
                </Border>
            </StackPanel>
            <Border x:Name="bdMobArquivos" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Arquivos do celular" Style="{StaticResource H2}"/>
                <DockPanel Margin="0,0,0,6">
                  <Button x:Name="btnMfPush" DockPanel.Dock="Right" Content="Enviar do PC" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <Button x:Name="btnMfPull" DockPanel.Dock="Right" Content="Copiar para o PC" Margin="8,0,0,0"/>
                  <Button x:Name="btnMfLoad" DockPanel.Dock="Right" Content="Abrir" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <Button x:Name="btnMfUp" DockPanel.Dock="Right" Content="↑ Subir" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBox x:Name="txtMfPath" Text="/sdcard/"/>
                </DockPanel>
                <TextBlock Text="Clique duas vezes numa pasta para entrar. Arraste arquivos do PC para a janela (com esta aba aberta) para enviar para a pasta atual." Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,6"/>
                <ListView x:Name="lvMf" Height="260" SelectionMode="Extended">
                  <ListView.View><GridView>
                    <GridViewColumn Header="" Width="34" DisplayMemberBinding="{Binding Ic}"/>
                    <GridViewColumn Header="Nome" Width="380" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Tamanho" Width="100" DisplayMemberBinding="{Binding Tamanho}"/>
                    <GridViewColumn Header="Modificado" Width="140" DisplayMemberBinding="{Binding Data}"/>
                  </GridView></ListView.View>
                </ListView>
                <Border Height="1" Background="#17FFFFFF" Margin="0,12,0,10"/>
                <TextBlock Text="Backup dos apps (APK)" Style="{StaticResource H2}"/>
                <TextBlock Text="Salva os instaladores de todos os apps que você instalou, para reinstalar depois de formatar ou trocar de celular. Os dados de dentro dos apps não vão junto." Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnApkBackup" Content="Fazer backup dos apps"/>
                  <Button x:Name="btnApkRestore" Content="Restaurar apps de um backup" Style="{StaticResource Ghost}"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border x:Name="bdMobApps" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Apps e bloatware do celular" Style="{StaticResource H2}"/>
                <TextBlock Text="Apps do sistema são removidos só para o seu usuário (--user 0): nada é apagado da ROM e dá para restaurar a qualquer momento." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnAndApps" Content="Carregar apps" Style="{StaticResource Ghost}"/>
                  <ComboBox x:Name="cbAndFiltro" Width="230" Margin="0,0,8,8" VerticalContentAlignment="Center">
                    <ComboBoxItem IsSelected="True">Bloatware sugerido</ComboBoxItem>
                    <ComboBoxItem>Apps que eu instalei</ComboBoxItem>
                    <ComboBoxItem>Todos os apps do sistema</ComboBoxItem>
                    <ComboBoxItem>Removidos / desativados</ComboBoxItem>
                    <ComboBoxItem>Menos usados (apps instalados)</ComboBoxItem>
                  </ComboBox>
                  <TextBox x:Name="txtAndBusca" Width="200" Margin="0,0,8,8"/>
                  <Button x:Name="btnAndRemover" Content="Remover" Style="{StaticResource Danger}"/>
                  <Button x:Name="btnAndDesativar" Content="Desativar" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnAndRestaurar" Content="Restaurar / reativar" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnAndAntigos" Content="Marcar sem uso há 90+ dias" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <TextBlock x:Name="tAndUso" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,6"/>
                <ListView x:Name="lvAnd" Height="340" SelectionMode="Extended">
                  <ListView.View><GridView>
                    <GridViewColumn Header="App" Width="220" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Pacote" Width="300" DisplayMemberBinding="{Binding Pacote}"/>
                    <GridViewColumn Header="Último uso" Width="130" DisplayMemberBinding="{Binding Uso}"/>
                    <GridViewColumn Header="Tamanho" Width="90" DisplayMemberBinding="{Binding Tamanho}"/>
                    <GridViewColumn Header="Tipo" Width="110" DisplayMemberBinding="{Binding Tipo}"/>
                    <GridViewColumn Header="Estado" Width="100" DisplayMemberBinding="{Binding Estado}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
            <Border x:Name="bdMobRodape" Background="#1E1E22" BorderBrush="#26262C" BorderThickness="1" CornerRadius="14" Padding="16,6" Margin="0,0,12,12">
              <DockPanel>
                <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
                  <Button x:Name="btnMobRodDiag" Style="{StaticResource Ghost}" Background="Transparent" BorderBrush="Transparent" Margin="0"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE9D9;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Diagnóstico"/></StackPanel></Button>
                  <Button x:Name="btnMobRodLimpeza" Style="{StaticResource Ghost}" Background="Transparent" BorderBrush="Transparent" Margin="0"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE74D;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Limpeza"/></StackPanel></Button>
                  <Button x:Name="btnMobRodMais" Style="{StaticResource Ghost}" Background="Transparent" BorderBrush="Transparent" Margin="0"><StackPanel Orientation="Horizontal"><TextBlock Text="Mais opções"/><TextBlock Text="&#xE70D;" FontFamily="{StaticResource Icons}" FontSize="11" Margin="8,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
                </StackPanel>
                <DockPanel VerticalAlignment="Center">
                  <TextBlock x:Name="tMobRodIc" Text="&#xE73E;" FontFamily="{StaticResource Icons}" Foreground="#6CCB5F" FontSize="14" Margin="0,0,10,0" VerticalAlignment="Center"/>
                  <TextBlock x:Name="tMobRodape" TextTrimming="CharacterEllipsis" Text="Pronto para uso" VerticalAlignment="Center" FontSize="13"/>
                </DockPanel>
              </DockPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>
        <!-- ===================== MODO PARTIDA ===================== -->
        <ScrollViewer x:Name="pPartida" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Central de jogos" Style="{StaticResource H1}"/>
            <TextBlock Text="Um clique antes de jogar: fecha o que pesa, deixa o PC no máximo e restaura tudo quando você terminar." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                  <Button x:Name="btnPartidaOn" Content="▶  Iniciar Modo Partida" FontSize="15" Padding="22,11"/>
                  <Button x:Name="btnPartidaOff" Content="Encerrar e restaurar" Style="{StaticResource Ghost}" FontSize="15" Padding="22,11"/>
                </StackPanel>
                <StackPanel VerticalAlignment="Center" Margin="0,0,16,0">
                  <TextBlock x:Name="tPartidaStatus" Text="● Desligado" Foreground="#C5C5C5" FontSize="18" FontWeight="SemiBold"/>
                  <TextBlock x:Name="tPartidaResumo" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  <TextBlock x:Name="tPartidaAuto" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  <StackPanel x:Name="spPartidaFech" Orientation="Horizontal" Visibility="Collapsed" Margin="0,8,0,0"><TextBlock x:Name="tPartidaFech" FontSize="13" VerticalAlignment="Center" TextWrapping="Wrap" MaxWidth="460" Margin="0,0,12,0"/><Button x:Name="btnPartidaReabrir" Content="Reabrir" Style="{StaticResource Ghost}" MinHeight="30" Padding="12,3" Margin="0" VerticalAlignment="Center"/></StackPanel>
                </StackPanel>
              </DockPanel>
            </Border>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Fechar estes programas" Style="{StaticResource H2}"/>
                  <TextBlock Text="Marcar ou desmarcar já salva. O ROdin pede para fechar e nunca força: se houver algo para salvar, o programa fica aberto." TextWrapping="Wrap" Style="{StaticResource Sub}" FontSize="11" Margin="0,0,0,8"/>
                  <Button x:Name="btnPartidaLista" Content="Atualizar lista" Style="{StaticResource Ghost}" HorizontalAlignment="Left"/>
                  <WrapPanel x:Name="wpPartidaProcs"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Ao iniciar" Style="{StaticResource H2}"/>
                  <CheckBox x:Name="oPower" Content="Plano de energia Desempenho Máximo" IsChecked="True"/>
                  <CheckBox x:Name="oRam" Content="Liberar memória em espera (standby)" IsChecked="True"/>
                  <CheckBox x:Name="oOverlay" Content="Mostrar o overlay (FPS e temperaturas)" IsChecked="True"/>
                  <CheckBox x:Name="oRec" Content="Gravar o desempenho da sessão" IsChecked="True"/>
                  <CheckBox x:Name="oReabrir" Content="Reabrir os programas fechados ao encerrar" IsChecked="True"/>
                  <CheckBox x:Name="oNotif" Content="Silenciar notificações do Windows durante o jogo" IsChecked="True"/>
                  <CheckBox x:Name="oPausar" Content="Pausar OneDrive e Windows Update durante o jogo" IsChecked="True"/>
                </StackPanel>
              </Border>
            </Grid>
            <Border x:Name="bdPartidaJogo" Style="{StaticResource Card}">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
                <StackPanel Margin="0,0,18,0">
                  <CheckBox x:Name="oLaunch" Content="Abrir o jogo (caminho .exe ou link steam://)"/>
                  <TextBox x:Name="txtGamePath" Margin="22,2,0,6"/>
                  <CheckBox x:Name="oAuto" Content="Ativar sozinho quando o jogo (processo ao lado) abrir"/>
                </StackPanel>
                <StackPanel Grid.Column="1">
                  <CheckBox x:Name="oPrio" Content="Prioridade alta para o processo do jogo"/>
                  <StackPanel Orientation="Horizontal" Margin="22,2,0,0">
                    <TextBlock Text="Processo:" VerticalAlignment="Center" Margin="0,0,6,0" Style="{StaticResource Sub}"/>
                    <TextBox x:Name="txtGameProc" Width="150" ToolTip="Nome do processo do jogo sem .exe (veja no Gerenciador de Tarefas > Detalhes). Ex.: cod"/>
                  </StackPanel>
                  <TextBlock Text="Se o anti-cheat bloquear a mudança de prioridade, o ROdin apenas ignora." Style="{StaticResource Sub}" FontSize="11" Margin="22,4,0,0"/>
                </StackPanel>
              </Grid>
            </Border>
            <Border x:Name="bdUltPartida" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="Última partida" Style="{StaticResource H2}"/>
                <UniformGrid x:Name="ugUltPartida" Columns="4"/>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== OVERLAY ===================== -->
        <ScrollViewer x:Name="pOverlay" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Central de jogos" Style="{StaticResource H1}"/>
            <TextBlock Text="FPS real, 1% mais baixos e o gráfico do tempo de quadro por cima do jogo, estilo Afterburner. Alt+O mostra ou esconde, Alt+M move, Alt+K deixa compacto." Style="{StaticResource Sub}" TextWrapping="Wrap" Margin="0,0,0,12"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Overlay" Style="{StaticResource H2}"/>
                <TextBlock Text="Fica por cima do jogo em modo Janela sem bordas. Em Tela cheia exclusiva o Windows esconde overlays externos: use o da NVIDIA (Alt+R), que também mostra o FPS." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnOverlay" Content="Mostrar / esconder overlay"/>
                  <ComboBox x:Name="cbOvPos" Width="210" Margin="0,0,8,8" VerticalContentAlignment="Center">
                    <ComboBoxItem IsSelected="True">Canto superior esquerdo</ComboBoxItem>
                    <ComboBoxItem>Canto superior direito</ComboBoxItem>
                    <ComboBoxItem>Canto inferior esquerdo</ComboBoxItem>
                    <ComboBoxItem>Canto inferior direito</ComboBoxItem>
                  </ComboBox>
                </WrapPanel>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== CONTA DE LUZ ===================== -->
        <ScrollViewer x:Name="pLuz" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <DockPanel Margin="0,0,12,12">
              <Border DockPanel.Dock="Right" VerticalAlignment="Bottom" Background="#26262B" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="12" Padding="4">
                <StackPanel x:Name="spLuzPer" Orientation="Horizontal"/>
              </Border>
              <StackPanel>
                <TextBlock Text="Conta de luz" Style="{StaticResource H1}"/>
                <TextBlock Text="Quanto o seu PC gasta de energia, em reais." Style="{StaticResource Sub}"/>
              </StackPanel>
            </DockPanel>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition Width="1.15*"/><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Gastando agora" Style="{StaticResource Sub}" FontSize="12"/>
                  <TextBlock x:Name="tLuzAgora" Text="—" FontSize="30" FontWeight="Bold" Foreground="#FCE100"/>
                  <TextBlock x:Name="tLuzAgoraDet" Text="Medindo..." TextWrapping="Wrap" Margin="0,2,0,0"/>
                  <TextBlock x:Name="tLuzAgoraDet2" Style="{StaticResource Sub}" FontSize="12"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Hoje" Style="{StaticResource Sub}" FontSize="12"/>
                  <TextBlock x:Name="tLuzHoje" Text="—" FontSize="30" FontWeight="Bold"/>
                  <TextBlock x:Name="tLuzHojeDet" Style="{StaticResource Sub}"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="2" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Este mês até agora" Style="{StaticResource Sub}" FontSize="12"/>
                  <TextBlock x:Name="tLuzMes" Text="—" FontSize="30" FontWeight="Bold"/>
                  <TextBlock x:Name="tLuzMesDet" Style="{StaticResource Sub}"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="3" Style="{StaticResource Card}" BorderBrush="#5A4A1F">
                <StackPanel>
                  <TextBlock Text="Previsão do mês" Style="{StaticResource Sub}" FontSize="12"/>
                  <TextBlock x:Name="tLuzPrev" Text="—" FontSize="30" FontWeight="Bold" Foreground="#FCE100"/>
                  <WrapPanel>
                    <Border x:Name="bdLuzComp" Background="#3A2F1A" CornerRadius="7" Padding="7,1" Margin="0,0,6,0" VerticalAlignment="Center" Visibility="Collapsed"><TextBlock x:Name="tLuzComp" FontSize="12" FontWeight="SemiBold" Foreground="#FCE100"/></Border>
                    <TextBlock x:Name="tLuzPrevDet" Style="{StaticResource Sub}" VerticalAlignment="Center"/>
                  </WrapPanel>
                </StackPanel>
              </Border>
            </Grid>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="400"/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <DockPanel>
                    <WrapPanel DockPanel.Dock="Right" VerticalAlignment="Center">
                      <TextBlock Text="■" Foreground="#F5B83D" Margin="0,0,4,0"/><TextBlock Text="jogando" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,12,0"/>
                      <TextBlock Text="■" Foreground="#60CDFF" Margin="0,0,4,0"/><TextBlock Text="usando" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,12,0"/>
                      <TextBlock Text="■" Foreground="#4A4A52" Margin="0,0,4,0"/><TextBlock Text="ligado parado" Style="{StaticResource Sub}" FontSize="12"/>
                    </WrapPanel>
                    <TextBlock x:Name="tLuzGrafTit" Text="Gasto por dia" Style="{StaticResource H2}" Margin="0"/>
                  </DockPanel>
                  <Canvas x:Name="cvLuz" Height="150" Margin="0,10,0,0" ClipToBounds="True" Background="Transparent"/>
                  <TextBlock x:Name="tLuzGrafNota" Style="{StaticResource Sub}" FontSize="12" Margin="0,6,0,0"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Para onde vai a energia" Style="{StaticResource H2}"/>
                  <Grid x:Name="gdLuzBarra" Height="12" Margin="0,0,0,12"/>
                  <Grid x:Name="gdLuzDiv"/>
                  <Border x:Name="bdLuzDica" Visibility="Collapsed" Background="#2E2A1A" BorderBrush="#5A4A1F" BorderThickness="1" CornerRadius="12" Padding="12,10" Margin="0,14,0,0">
                    <StackPanel>
                      <TextBlock x:Name="tLuzDica" TextWrapping="Wrap"/>
                      <Button x:Name="btnLuzSuspender" Content="Suspender após 20 min" HorizontalAlignment="Left" Margin="0,8,0,0"/>
                    </StackPanel>
                  </Border>
                </StackPanel>
              </Border>
            </Grid>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <WrapPanel DockPanel.Dock="Right" VerticalAlignment="Center">
                  <Button x:Name="btnLuzTarifa" Content="Mudar tarifa" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnLuzMonitor" Content="Monitor: 30 W" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnLuzExportar" Content="Exportar mês" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <Border Width="36" Height="36" CornerRadius="10" Background="#3A2F1A" Margin="0,0,14,0" VerticalAlignment="Center">
                  <TextBlock Text="&#xE945;" FontFamily="{StaticResource Icons}" FontSize="17" Foreground="#FCE100" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>
                <StackPanel VerticalAlignment="Center">
                  <TextBlock x:Name="tLuzTarifa" FontWeight="SemiBold"/>
                  <TextBlock x:Name="tLuzTarifaSub" Style="{StaticResource Sub}" FontSize="12"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <Border x:Name="bdLuzEditar" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="Tarifa e monitor" Style="{StaticResource H2}"/>
                <WrapPanel>
                  <TextBlock Text="Tarifa (R$ por kWh, com impostos)" VerticalAlignment="Center" Margin="0,0,8,8"/>
                  <TextBox x:Name="tbLuzTarifa" Width="80" Margin="0,0,24,8" VerticalContentAlignment="Center"/>
                  <TextBlock Text="Monitor (W)" VerticalAlignment="Center" Margin="0,0,8,8"/>
                  <TextBox x:Name="tbLuzMonitor" Width="60" Margin="0,0,24,8" VerticalContentAlignment="Center"/>
                  <Button x:Name="btnLuzSalvar" Content="Salvar"/>
                  <Button x:Name="btnLuzCancelar" Content="Cancelar" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <TextBlock Text="Na conta de luz: divida o valor total pelo consumo em kWh do mês. Assim a tarifa já sai com impostos e bandeira. Monitor: veja a etiqueta atrás dele (um de 24 polegadas gasta perto de 25 W; use 0 se não quiser contar)." Style="{StaticResource Sub}" FontSize="12"/>
              </StackPanel>
            </Border>
            <TextBlock Text="Medido pelos sensores do processador e da placa de vídeo (LibreHardwareMonitor e NVIDIA), só enquanto o ROdin está aberto ou na bandeja. O resto do PC é estimado. Sem os sensores, o consumo é estimado pelo uso." Style="{StaticResource Sub}" FontSize="12" Margin="0,0,12,12"/>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== LINHA DO TEMPO ===================== -->
        <ScrollViewer x:Name="pLinha" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Linha do tempo" Style="{StaticResource H1}"/>
            <TextBlock Text="O que aconteceu no seu PC e quando. Ajuda a achar o que causou um problema." Style="{StaticResource Sub}" Margin="0,0,0,14"/>
            <Border x:Name="bdTlInsight" Style="{StaticResource Card}">
              <DockPanel>
                <StackPanel x:Name="spTlNum" DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0"/>
                <StackPanel VerticalAlignment="Center">
                  <TextBlock x:Name="tTlInsightTit" Text="Lendo os registros do Windows..." Style="{StaticResource H2}" Margin="0,0,0,2"/>
                  <TextBlock x:Name="tTlInsight" Style="{StaticResource Sub}" TextWrapping="Wrap"/>
                  <WrapPanel x:Name="wpTlInsight" Margin="0,8,0,0"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <DockPanel Margin="0,0,12,4">
              <StackPanel x:Name="spTlDir" DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Top" Margin="8,0,0,8">
                <Grid Width="120" Margin="0,0,8,0">
                  <TextBox x:Name="tbTlBusca" VerticalContentAlignment="Center" Padding="8,6"/>
                  <TextBlock x:Name="tTlBuscaDica" Text="Procurar..." IsHitTestVisible="False" Foreground="#9D9D9D" Margin="11,0,0,0" VerticalAlignment="Center"/>
                </Grid>
                <ComboBox x:Name="cbTlPeriodo" Width="135" Margin="0,0,8,0" VerticalContentAlignment="Center">
                  <ComboBoxItem>Últimos 7 dias</ComboBoxItem>
                  <ComboBoxItem IsSelected="True">Últimos 30 dias</ComboBoxItem>
                  <ComboBoxItem>Últimos 90 dias</ComboBoxItem>
                </ComboBox>
                <Button x:Name="btnTlAtualizar" Content="Atualizar" Style="{StaticResource Ghost}" Margin="0"/>
              </StackPanel>
              <WrapPanel x:Name="wpTlFiltros"/>
            </DockPanel>
            <Border x:Name="bdTlFoco" Visibility="Collapsed" Background="#1460CDFF" BorderBrush="#4D60CDFF" BorderThickness="1" CornerRadius="10" Padding="12,8" Margin="0,0,12,10">
              <DockPanel>
                <Button x:Name="btnTlFocoSair" DockPanel.Dock="Right" Content="Mostrar tudo" Style="{StaticResource Ghost}" Margin="0"/>
                <TextBlock x:Name="tTlFoco" VerticalAlignment="Center" TextWrapping="Wrap"/>
              </DockPanel>
            </Border>
            <Grid x:Name="gTlA">
              <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
              <Grid.ColumnDefinitions><ColumnDefinition Width="8*"/><ColumnDefinition Width="3*"/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}" Padding="20,6,20,12" VerticalAlignment="Top">
                <StackPanel>
                  <TextBlock x:Name="tTlStatus" Text="Lendo os registros do Windows..." Style="{StaticResource Sub}" Margin="0,12,0,6"/>
                  <ScrollViewer x:Name="svTl" VerticalScrollBarVisibility="Auto"><StackPanel>
                  <StackPanel x:Name="spTl"/>
                  <Button x:Name="btnTlMais" Content="Mostrar mais" Style="{StaticResource Ghost}" HorizontalAlignment="Left" Margin="0,10,0,0" Visibility="Collapsed"/>
                  </StackPanel></ScrollViewer>
                </StackPanel>
              </Border>
              <StackPanel Grid.Column="1">
                <Border Style="{StaticResource Card}">
                  <StackPanel>
                    <TextBlock Text="Ligado por dia" Style="{StaticResource H2}"/>
                    <Canvas x:Name="cvTlDias" Height="80" ClipToBounds="True" Background="Transparent"/>
                    <TextBlock x:Name="tTlDias" Style="{StaticResource Sub}" FontSize="12" Margin="0,6,0,0"/>
                  </StackPanel>
                </Border>
                <Border Style="{StaticResource Card}">
                  <StackPanel>
                    <TextBlock Text="O que mudou antes de um problema?" Style="{StaticResource H2}" TextWrapping="Wrap" Margin="0,0,0,4"/>
                    <TextBlock Text="Escolha o dia em que começou e veja só o que foi instalado ou atualizado na semana antes." Style="{StaticResource Sub}" FontSize="12.5" Margin="0,0,0,10"/>
                    <ComboBox x:Name="cbTlDia"/>
                  </StackPanel>
                </Border>
              </StackPanel>
            </Grid>
            <TextBlock Text="Lido dos registros do próprio Windows (ligar, desligar, telas azuis, Windows Update e instalações), do histórico de drivers e da Atividade do ROdin. Nada sai do seu PC." Style="{StaticResource Sub}" FontSize="12" Margin="0,0,12,12"/>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== DISPOSITIVOS ANDROID ===================== -->
        <ScrollViewer x:Name="pDispositivos" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <DockPanel Margin="0,0,12,14">
              <WrapPanel DockPanel.Dock="Right" VerticalAlignment="Bottom">
                <Button x:Name="btnHubProcurar" Content="Procurar de novo" Style="{StaticResource Ghost}"/>
                <Button x:Name="btnHubConectar" Content="+ Conectar dispositivo" Margin="0"/>
              </WrapPanel>
              <StackPanel>
                <TextBlock Text="Dispositivos Android" Style="{StaticResource H1}"/>
                <TextBlock Text="Tudo que tem Android na sua casa, num lugar só: celular, tablet, relógio, TV e TV Box." Style="{StaticResource Sub}"/>
              </StackPanel>
            </DockPanel>
            <Border x:Name="bdHubAdb" Style="{StaticResource Card}" Visibility="Collapsed" BorderBrush="#5A4A1F">
              <DockPanel>
                <Button x:Name="btnHubAdb" DockPanel.Dock="Right" Content="Baixar ADB (Google)" VerticalAlignment="Center" Margin="12,0,0,0"/>
                <StackPanel>
                  <TextBlock Text="Falta o ADB" FontWeight="SemiBold"/>
                  <TextBlock Text="É a ferramenta oficial do Google que o ROdin usa para falar com celulares e TVs (≈ 7 MB). Baixe uma vez e pronto." Style="{StaticResource Sub}"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <TextBlock x:Name="tHubStatus" Text="Procurando aparelhos..." Style="{StaticResource Sub}" Margin="0,0,0,10"/>
            <UniformGrid x:Name="ugHub" Columns="3" Margin="0,0,0,8"/>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== DESEMPENHO ===================== -->
        <ScrollViewer x:Name="pDesempenho" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Central de jogos" Style="{StaticResource H1}"/>
            <TextBlock Text="Grave suas partidas, compare antes e depois e veja a latência até os servidores." Style="{StaticResource Sub}" Margin="0,0,0,12"/>
            <Border HorizontalAlignment="Left" Background="#26262B" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="12" Padding="4" Margin="0,0,0,12">
              <StackPanel x:Name="spDsAbas" Orientation="Horizontal"/>
            </Border>
            <StackPanel x:Name="spMapas" Visibility="Collapsed"/>
            <Border x:Name="bdDsPartidas" Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel Margin="0,0,0,8">
                  <WrapPanel DockPanel.Dock="Right">
                    <TextBlock Text="Meta de FPS" Style="{StaticResource Sub}" FontSize="12" VerticalAlignment="Center" Margin="0,0,6,8"/>
                    <TextBox x:Name="tbMetaFps" Width="56" Margin="0,0,12,8" VerticalContentAlignment="Center"/>
                    <Button x:Name="btnPmBaixar" Content="Baixar PresentMon" Visibility="Collapsed"/>
                    <Button x:Name="btnRec" Content="●  Gravar agora"/>
                    <Button x:Name="btnRecStop" Content="Parar e salvar" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnSessaoPasta" Content="Abrir pasta" Style="{StaticResource Ghost}"/>
                  </WrapPanel>
                  <StackPanel>
                    <TextBlock Text="Partidas gravadas" Style="{StaticResource H2}" Margin="0"/>
                    <TextBlock x:Name="tPmStatus" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/>
                  </StackPanel>
                </DockPanel>
                <TextBlock x:Name="tRecStatus" Style="{StaticResource Sub}"/>
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="250"/><ColumnDefinition/></Grid.ColumnDefinitions>
                  <StackPanel Margin="0,0,12,0">
                    <ListBox x:Name="cbSessoes" Background="Transparent" BorderThickness="0" MaxHeight="420" SelectionMode="Extended" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
                    <TextBlock Text="Ctrl+clique em duas partidas para comparar." Style="{StaticResource Sub}" FontSize="11" TextWrapping="Wrap" Margin="4,6,0,0"/>
                  </StackPanel>
                  <StackPanel Grid.Column="1">
                    <UniformGrid x:Name="ugSessKpi" Columns="5" Margin="0,0,0,8"/>
                    <Border Background="#26000000" CornerRadius="8" Height="220" Padding="6">
                      <Canvas x:Name="cvChart" ClipToBounds="True"/>
                    </Border>
                    <WrapPanel Margin="0,6,0,6">
                      <TextBlock x:Name="lgSessFps" Text="■ FPS" Foreground="#60CDFF" Margin="0,0,16,0" Cursor="Hand" Tag="Fps" ToolTip="Clique para mostrar ou esconder"/>
                      <TextBlock x:Name="lgSessCpu" Text="■ CPU %" Foreground="__ACC__" Margin="0,0,16,0" Cursor="Hand" Tag="Cpu" ToolTip="Clique para mostrar ou esconder"/>
                      <TextBlock x:Name="lgSessGpu" Text="■ GPU %" Foreground="#6CCB5F" Margin="0,0,16,0" Cursor="Hand" Tag="Gpu" ToolTip="Clique para mostrar ou esconder"/>
                      <TextBlock x:Name="lgSessGpuTemp" Text="■ Temp. GPU °C" Foreground="#FF99A4" Margin="0,0,16,0" Cursor="Hand" Tag="GpuTemp" ToolTip="Clique para mostrar ou esconder"/>
                      <TextBlock x:Name="lgSessCpuTemp" Text="■ Temp. CPU °C" Foreground="#FCE100" Margin="0,0,16,0" Cursor="Hand" Tag="CpuTemp" ToolTip="Clique para mostrar ou esconder"/>
                      <TextBlock x:Name="lgSessPing" Text="■ Ping ms" Foreground="#B57BFF" Margin="0,0,16,0" Cursor="Hand" Tag="Ping" ToolTip="Clique para mostrar ou esconder"/>
                    </WrapPanel>
                    <Border x:Name="bdSessNota" Visibility="Collapsed" Background="#1460CDFF" BorderBrush="#4D60CDFF" BorderThickness="1" CornerRadius="10" Padding="12,8">
                      <TextBlock x:Name="tSessaoRes" TextWrapping="Wrap"/>
                    </Border>
                  </StackPanel>
                </Grid>
              </StackPanel>
            </Border>
            <Border x:Name="bdDsBench" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <DockPanel Margin="0,0,0,8">
                  <Button x:Name="btnBench" DockPanel.Dock="Right" Content="Rodar benchmark" Margin="0"/>
                  <StackPanel>
                    <TextBlock Text="Benchmark" Style="{StaticResource H2}" Margin="0"/>
                    <TextBlock x:Name="tBench" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Text="CPU (1 núcleo e todos), memória e SSD. Compare antes e depois de otimizar. Leva cerca de 1 minuto; feche os jogos."/>
                  </StackPanel>
                </DockPanel>
                <UniformGrid x:Name="ugBench" Columns="5"/>
              </StackPanel>
            </Border>
            <Border x:Name="bdDsLat" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <DockPanel Margin="0,0,0,8">
                  <Button x:Name="btnPingJogos" DockPanel.Dock="Right" Content="Medir" Margin="0"/>
                  <StackPanel>
                    <TextBlock Text="Latência para os servidores de jogos" Style="{StaticResource H2}" Margin="0"/>
                    <TextBlock Text="20 medições em cada região de nuvem onde ficam os servidores dos jogos. Oscilação alta ou perda de pacotes é problema na rede, não no PC." Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/>
                  </StackPanel>
                </DockPanel>
                <UniformGrid x:Name="ugLat" Columns="5"/>
                <TextBlock x:Name="tPingJogos" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,0"/>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== ARQUIVOS ===================== -->
        <ScrollViewer x:Name="pArquivos" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Arquivos" Style="{StaticResource H1}"/>
            <TextBlock Text="Descubra o que está ocupando espaço e encontre arquivos duplicados." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <WrapPanel x:Name="wpArqAbas" Margin="0,0,0,12">
              <Button x:Name="tabArqGanhos" Content="Ganhos rápidos" Tag="Ganhos" Margin="0,0,8,0"/>
              <Button x:Name="tabArqMapa" Content="Mapa do disco" Tag="Mapa" Style="{StaticResource Ghost}" Margin="0,0,8,0"/>
              <Button x:Name="tabArqMaiores" Content="Maiores arquivos" Tag="Maiores" Style="{StaticResource Ghost}" Margin="0,0,8,0"/>
              <Button x:Name="tabArqDup" Content="Duplicados" Tag="Dup" Style="{StaticResource Ghost}"/>
            </WrapPanel>
            <Border x:Name="bdArqGanhos" Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="btnGanhosAtualizar" DockPanel.Dock="Right" Content="Atualizar" Style="{StaticResource Ghost}" Margin="0"/>
                  <TextBlock Text="Ganhos rápidos" Style="{StaticResource H2}"/>
                </DockPanel>
                <TextBlock x:Name="tGanhos" Style="{StaticResource Sub}" Text="Procurando espaço fácil de liberar..."/>
                <UniformGrid x:Name="ugGanhos" Columns="4" Margin="0,8,0,0"/>
              </StackPanel>
            </Border>
            <Border x:Name="bdArqMapa" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="Mapa do disco" Style="{StaticResource H2}"/>
                <DockPanel Margin="0,0,0,8">
                  <Button x:Name="btnMapaUp" DockPanel.Dock="Right" Content="↑ Subir" Style="{StaticResource Ghost}" Margin="8,0,0,0" Visibility="Collapsed"/>
                  <Button x:Name="btnMapa" DockPanel.Dock="Right" Content="Analisar" Margin="8,0,0,0"/>
                  <Button x:Name="btnMapaPasta" DockPanel.Dock="Right" Content="Escolher pasta" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBox x:Name="txtMapa" Text="C:\" Visibility="Collapsed"/>
                  <WrapPanel x:Name="wpMapaCaminho" VerticalAlignment="Center"/>
                </DockPanel>
                <TextBlock x:Name="tMapa" Style="{StaticResource Sub}" Text="Clique duas vezes numa pasta para entrar nela. Botão direito para mais opções." Margin="0,0,0,6"/>
                <ListView x:Name="lvMapa" Height="340">
                  <ListView.ContextMenu>
                    <ContextMenu>
                      <MenuItem x:Name="miMapaAbrir" Header="Abrir no Explorer"/>
                      <MenuItem x:Name="miMapaCopiar" Header="Copiar caminho"/>
                      <Separator/>
                      <MenuItem x:Name="miMapaLixeira" Header="Enviar para a Lixeira"/>
                    </ContextMenu>
                  </ListView.ContextMenu>
                  <ListView.View><GridView>
                    <GridViewColumn Header="Nome" Width="260" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Tamanho" Width="90" DisplayMemberBinding="{Binding Tamanho}"/>
                    <GridViewColumn Header="%" Width="55" DisplayMemberBinding="{Binding Pct}"/>
                    <GridViewColumn Header="Uso" Width="170">
                      <GridViewColumn.CellTemplate><DataTemplate><ProgressBar Width="150" Height="8" Maximum="100" Value="{Binding PctN, Mode=OneWay}"/></DataTemplate></GridViewColumn.CellTemplate>
                    </GridViewColumn>
                    <GridViewColumn Header="O que é" Width="300" DisplayMemberBinding="{Binding Dica}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
            <Border x:Name="bdArqMaiores" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="Maiores arquivos" Style="{StaticResource H2}"/>
                <WrapPanel Margin="0,0,0,8">
                  <TextBlock Text="Unidade:" VerticalAlignment="Center" Margin="0,0,6,0"/>
                  <ComboBox x:Name="cbMaioresDisco" Width="80" Margin="0,0,12,0"/>
                  <TextBlock Text="Tipo:" VerticalAlignment="Center" Margin="0,0,6,0"/>
                  <ComboBox x:Name="cbMaioresTipo" Width="150" Margin="0,0,12,0">
                    <ComboBoxItem IsSelected="True">Todos</ComboBoxItem>
                    <ComboBoxItem>Vídeos</ComboBoxItem>
                    <ComboBoxItem>Instaladores</ComboBoxItem>
                    <ComboBoxItem>ISOs e imagens</ComboBoxItem>
                    <ComboBoxItem>Compactados</ComboBoxItem>
                  </ComboBox>
                  <Button x:Name="btnMaiores" Content="Procurar os 50 maiores"/>
                </WrapPanel>
                <TextBlock x:Name="tMaiores" Style="{StaticResource Sub}" Text="Procura no disco inteiro, sem entrar nas pastas do Windows. Botão direito para opções." Margin="0,0,0,6"/>
                <ListView x:Name="lvMaiores" Height="360">
                  <ListView.ContextMenu>
                    <ContextMenu>
                      <MenuItem x:Name="miMaioresAbrir" Header="Mostrar no Explorer"/>
                      <MenuItem x:Name="miMaioresCopiar" Header="Copiar caminho"/>
                      <Separator/>
                      <MenuItem x:Name="miMaioresLixeira" Header="Enviar para a Lixeira"/>
                    </ContextMenu>
                  </ListView.ContextMenu>
                  <ListView.View><GridView>
                    <GridViewColumn Header="Arquivo" Width="250" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Tamanho" Width="90" DisplayMemberBinding="{Binding Tamanho}"/>
                    <GridViewColumn Header="Tipo" Width="100" DisplayMemberBinding="{Binding Tipo}"/>
                    <GridViewColumn Header="Modificado" Width="95" DisplayMemberBinding="{Binding Data}"/>
                    <GridViewColumn Header="Pasta" Width="340" DisplayMemberBinding="{Binding Pasta}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
            <Border x:Name="bdArqDup" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="Arquivos duplicados" Style="{StaticResource H2}"/>
                <WrapPanel x:Name="wpDupPastas" Margin="0,0,0,8"/>
                <DockPanel Margin="0,0,0,8">
                  <Button x:Name="btnDup" DockPanel.Dock="Right" Content="Procurar" Margin="8,0,0,0"/>
                  <Button x:Name="btnDupPasta" DockPanel.Dock="Right" Content="+ Outra" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBox x:Name="txtDup"/>
                </DockPanel>
                <WrapPanel>
                  <TextBlock Text="Tamanho mínimo:" VerticalAlignment="Center" Margin="0,0,6,8"/>
                  <ComboBox x:Name="cbDupMin" Width="110" Margin="0,0,8,8" VerticalContentAlignment="Center">
                    <ComboBoxItem Tag="102400">100 KB</ComboBoxItem>
                    <ComboBoxItem Tag="1048576" IsSelected="True">1 MB</ComboBoxItem>
                    <ComboBoxItem Tag="10485760">10 MB</ComboBoxItem>
                    <ComboBoxItem Tag="104857600">100 MB</ComboBoxItem>
                  </ComboBox>
                  <TextBlock Text="Manter:" VerticalAlignment="Center" Margin="4,0,6,8"/>
                  <ComboBox x:Name="cbDupRegra" Width="150" Margin="0,0,8,8">
                    <ComboBoxItem IsSelected="True">A mais antiga</ComboBoxItem>
                    <ComboBoxItem>A mais nova</ComboBoxItem>
                    <ComboBoxItem>O nome mais curto</ComboBoxItem>
                  </ComboBox>
                  <Button x:Name="btnDupAuto" Content="Marcar as cópias" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnDupDel" Content="Enviar selecionados para a Lixeira" Style="{StaticResource Danger}"/>
                </WrapPanel>
                <TextBlock x:Name="tDup" Style="{StaticResource Sub}" Margin="0,0,0,6"/>
                <ListView x:Name="lvDup" Height="300" SelectionMode="Extended">
                  <ListView.View><GridView>
                    <GridViewColumn Header="Grupo" Width="55" DisplayMemberBinding="{Binding Grupo}"/>
                    <GridViewColumn Header="" Width="60" DisplayMemberBinding="{Binding Fica}"/>
                    <GridViewColumn Header="Arquivo" Width="470" DisplayMemberBinding="{Binding Arquivo}"/>
                    <GridViewColumn Header="Tamanho" Width="90" DisplayMemberBinding="{Binding Tamanho}"/>
                    <GridViewColumn Header="Modificado" Width="130" DisplayMemberBinding="{Binding Modificado}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== DISCOS ===================== -->
        <ScrollViewer x:Name="pDiscos" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Discos" Style="{StaticResource H1}"/>
            <TextBlock Text="Unidades do PC, saúde dos SSDs e HDs (SMART) e formatação com travas de segurança." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <DockPanel Margin="0,0,0,10">
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
                <Button x:Name="btnDiscoBackup" Content="Fazer backup da selecionada" Style="{StaticResource Ghost}"/>
                <Button x:Name="btnDiscosAtualizar" Content="Atualizar" Style="{StaticResource Ghost}"/>
              </StackPanel>
              <TextBlock x:Name="tDiscos" Style="{StaticResource Sub}" Text="Lendo as unidades..." VerticalAlignment="Center"/>
            </DockPanel>
            <UniformGrid x:Name="ugDiscos" Columns="2"/>
            <StackPanel x:Name="spDiscoNovo"/>
            <ListView x:Name="lvDiscos" Visibility="Collapsed"/>
            <TextBlock x:Name="tSmart" Visibility="Collapsed"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="btnFmtAbrir" DockPanel.Dock="Right" Content="Abrir ▾" Style="{StaticResource Ghost}" Margin="0"/>
                  <StackPanel>
                    <TextBlock Text="⚠  Formatar unidade" Style="{StaticResource H2}" Foreground="#FF99A4" Margin="0"/>
                    <TextBlock x:Name="tFmtResumo" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/>
                  </StackPanel>
                </DockPanel>
                <StackPanel x:Name="spFmt" Visibility="Collapsed" Margin="0,10,0,0">
                <TextBlock Style="{StaticResource Sub}" Margin="0,0,0,10" Text="Apaga todos os arquivos da unidade selecionada (formatação rápida, a melhor para SSD). O disco do Windows, partições de sistema, o disco onde o ROdin está e o do arquivo de paginação ficam bloqueados. Faça backup antes."/>
                <WrapPanel>
                  <TextBlock Text="Sistema de arquivos:" VerticalAlignment="Center" Margin="0,0,6,8"/>
                  <ComboBox x:Name="cbFormatoFs" Width="110" Margin="0,0,16,8" VerticalContentAlignment="Center">
                    <ComboBoxItem Tag="NTFS" IsSelected="True">NTFS</ComboBoxItem>
                    <ComboBoxItem Tag="exFAT">exFAT</ComboBoxItem>
                  </ComboBox>
                  <TextBlock Text="Nome da unidade:" VerticalAlignment="Center" Margin="0,0,6,8"/>
                  <TextBox x:Name="txtFormatoRotulo" Width="180" Margin="0,0,16,8"/>
                  <Button x:Name="btnFormatar" Content="Formatar unidade selecionada" Style="{StaticResource Danger}" IsEnabled="False"/>
                </WrapPanel>
                <TextBlock Style="{StaticResource Sub}" FontSize="12" Text="NTFS: padrão para discos internos, jogos e programas. exFAT: para levar o disco entre Windows, Mac, TV e console (nome de até 11 letras)."/>
                </StackPanel>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== BACKUP ===================== -->
        <ScrollViewer x:Name="pBackup" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Backup e formatação" Style="{StaticResource H1}"/>
            <WrapPanel x:Name="wpBkAbas" Margin="0,0,0,12" DockPanel.Dock="Top"/>
            <TextBlock Text="Copie HDs, pen drives e pastas, e antes de formatar salve drivers, redes Wi-Fi e a lista de programas." Style="{StaticResource Sub}" Margin="0,0,0,16"/>
            <Border x:Name="bdBkCopiar" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Copiar unidade ou pasta" Style="{StaticResource H2}"/>
                <TextBlock Text="Copia um HD, pen drive ou pasta para outro lugar. Na segunda vez, copia só o que é novo ou mudou." Style="{StaticResource Sub}" Margin="0,0,0,10"/>
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="40"/><ColumnDefinition/></Grid.ColumnDefinitions>
                  <StackPanel>
                    <TextBlock Text="Origem" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,4"/>
                    <DockPanel><Button x:Name="btnCopOrig" DockPanel.Dock="Right" Content="Escolher" Style="{StaticResource Ghost}" Margin="8,0,0,0"/><TextBox x:Name="txtCopOrig"/></DockPanel>
                    <TextBlock x:Name="tCopOrigInfo" Style="{StaticResource Sub}" FontSize="11" Margin="0,4,0,0"/>
                  </StackPanel>
                  <TextBlock Grid.Column="1" Text="&#xE72A;" FontFamily="{StaticResource Icons}" HorizontalAlignment="Center" VerticalAlignment="Center" Foreground="#9D9D9D"/>
                  <StackPanel Grid.Column="2">
                    <TextBlock Text="Destino" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,4"/>
                    <DockPanel><Button x:Name="btnCopDest" DockPanel.Dock="Right" Content="Escolher" Style="{StaticResource Ghost}" Margin="8,0,0,0"/><TextBox x:Name="txtCopDest"/></DockPanel>
                    <TextBlock x:Name="tCopDestInfo" Style="{StaticResource Sub}" FontSize="11" Margin="0,4,0,0"/>
                  </StackPanel>
                </Grid>
                <TextBlock Text="Modo" Style="{StaticResource Sub}" FontSize="12" Margin="0,12,0,4"/>
                <RadioButton x:Name="rbCopAdd" GroupName="cop" IsChecked="True" Foreground="#FFFFFF" Content="Só adicionar: copia o que é novo ou mudou e nunca apaga nada no destino (recomendado)"/>
                <RadioButton x:Name="rbCopMir" GroupName="cop" Foreground="#FFFFFF" Margin="0,6,0,0" Content="Espelhar: o destino fica idêntico à origem, apagando no destino o que você apagou na origem"/>
                <CheckBox x:Name="chkCopAuto" Content="Fazer este backup sozinho quando esta unidade for conectada (nunca apaga nada do backup)" Margin="0,10,0,0" IsEnabled="False"/>
                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,10,0,0">
                  <Button x:Name="btnCopSim" Content="Simular" Style="{StaticResource Ghost}" ToolTip="Mostra o que seria copiado (e apagado, no modo Espelhar) sem mexer em nada"/>
                  <Button x:Name="btnCopIniciar" Content="Iniciar backup"/>
                </StackPanel>
                <Border x:Name="bdCopProg" Visibility="Collapsed" Margin="0,12,0,0" Padding="14,10" CornerRadius="8" Background="#0DFFFFFF">
                  <StackPanel>
                    <TextBlock x:Name="tCopTitulo" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                    <StackPanel Orientation="Horizontal" Margin="0,6,0,4">
                      <TextBlock x:Name="tCopPct" Text="0%" FontSize="30" FontWeight="SemiBold" Margin="0,0,12,0"/>
                      <TextBlock x:Name="tCopInfo" Style="{StaticResource Sub}" FontSize="12" VerticalAlignment="Center" TextWrapping="Wrap" MaxWidth="560"/>
                    </StackPanel>
                    <ProgressBar x:Name="pbCop" Height="8" Maximum="100"/>
                    <DockPanel Margin="0,6,0,0">
                      <TextBlock x:Name="tCopEta" DockPanel.Dock="Right" Style="{StaticResource Sub}" FontSize="12"/>
                      <TextBlock x:Name="tCopVel" Style="{StaticResource Sub}" FontSize="12"/>
                    </DockPanel>
                    <TextBlock x:Name="tCopAgora" Style="{StaticResource Sub}" FontSize="11" Margin="0,4,0,0" TextTrimming="CharacterEllipsis"/>
                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,8,0,0">
                      <Button x:Name="btnCopAbrir" Content="Abrir destino" Style="{StaticResource Ghost}"/>
                      <Button x:Name="btnCopCancelar" Content="Cancelar" Style="{StaticResource Ghost}" Foreground="#FF99A4"/>
                    </StackPanel>
                  </StackPanel>
                </Border>
                <Border Background="#0DFFFFFF" CornerRadius="8" Padding="12,8" Margin="0,12,0,0">
                  <StackPanel>
                    <WrapPanel>
                      <CheckBox x:Name="chkCopSemanal" Content="Repetir esta cópia sozinho toda semana" VerticalAlignment="Center" Margin="0,0,12,0"/>
                      <ComboBox x:Name="cbCopDia" Width="110" Margin="0,0,8,0"><ComboBoxItem>Domingo</ComboBoxItem><ComboBoxItem>Segunda</ComboBoxItem><ComboBoxItem>Terça</ComboBoxItem><ComboBoxItem>Quarta</ComboBoxItem><ComboBoxItem>Quinta</ComboBoxItem><ComboBoxItem>Sexta</ComboBoxItem><ComboBoxItem IsSelected="True">Sábado</ComboBoxItem></ComboBox>
                      <TextBox x:Name="tbCopHora" Text="12:00" Width="60"/>
                    </WrapPanel>
                    <TextBlock x:Name="tCopAuto" Style="{StaticResource Sub}" FontSize="12" Margin="0,6,0,0" TextWrapping="Wrap" Text="Só copia o que mudou desde a última vez (o resto fica como está). O PC precisa estar ligado no horário."/>
                  </StackPanel>
                </Border>
                <TextBlock Text="Histórico" Style="{StaticResource Sub}" FontSize="12" Margin="0,14,0,4"/>
                <ListView x:Name="lvCopHist" Height="150">
                  <ListView.View><GridView>
                    <GridViewColumn Header="Data" Width="110" DisplayMemberBinding="{Binding Data}"/>
                    <GridViewColumn Header="Origem → destino" Width="400" DisplayMemberBinding="{Binding Rota}"/>
                    <GridViewColumn Header="Copiados" Width="130" DisplayMemberBinding="{Binding Copiados}"/>
                    <GridViewColumn Header="Duração" Width="80" DisplayMemberBinding="{Binding Duracao}"/>
                    <GridViewColumn Header="Resultado" Width="160" DisplayMemberBinding="{Binding Resultado}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
            <Border x:Name="bdBkFazer" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="1. Fazer backup" Style="{StaticResource H2}"/>
                <DockPanel Margin="0,0,0,8">
                  <Button x:Name="btnBkPasta" DockPanel.Dock="Right" Content="Escolher pasta/pendrive" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBox x:Name="txtBk"/>
                </DockPanel>
                <WrapPanel>
                  <CheckBox x:Name="bkDrivers" Content="Drivers" IsChecked="True"/>
                  <CheckBox x:Name="bkWifi" Content="Redes Wi-Fi (protegidas com senha)" IsChecked="True"/>
                  <CheckBox x:Name="bkApps" Content="Lista de programas (para reinstalar)" IsChecked="True"/>
                  <CheckBox x:Name="bkPessoal" Content="Área de Trabalho, Documentos, Imagens, Vídeos e Downloads"/>
                  <CheckBox x:Name="bkSaves" Content="Saves de jogos (Saved Games e My Games)" IsChecked="True"/>
                  <CheckBox x:Name="bkFav" Content="Favoritos do Chrome e do Edge" IsChecked="True"/>
                  <CheckBox x:Name="bkChave" Content="Chave do Windows (protegida com senha)" IsChecked="True"/>
                  <CheckBox x:Name="bkRodin" Content="Configurações do ROdin" IsChecked="True"/>
                </WrapPanel>
                <TextBlock x:Name="tBkTam" Style="{StaticResource Sub}" FontSize="12" Margin="0,4,0,0" TextWrapping="Wrap" Text="Escolha a pasta ou o pendrive para ver o tamanho e se cabe."/>
                <TextBlock Text="As senhas do Wi-Fi e a chave do Windows vão num arquivo cifrado, com uma senha que você cria ao fazer o backup. O resto não é cifrado: mantenha o pendrive com você. As senhas salvas nos navegadores não vão no backup: entre com sua conta Google/Microsoft no navegador para sincronizar." Style="{StaticResource Sub}" FontSize="11" Margin="0,4,0,10" TextWrapping="Wrap"/>
                <TextBlock x:Name="tBkFalta" FontSize="12.5" TextWrapping="Wrap" Foreground="#F5B83D" Visibility="Collapsed" Margin="0,0,0,10"/>
                <Button x:Name="btnBackupPC" Content="Fazer backup" HorizontalAlignment="Left"/>
              </StackPanel>
            </Border>
            <Border x:Name="bdBkRest" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="2. Restaurar depois de formatar" Style="{StaticResource H2}"/>
                <DockPanel Margin="0,0,0,8">
                  <Button x:Name="btnRsPasta" DockPanel.Dock="Right" Content="Escolher pasta do backup" Style="{StaticResource Ghost}" Margin="8,0,0,0"/>
                  <TextBox x:Name="txtRs"/>
                </DockPanel>
                <TextBlock Text="Escolha a pasta ROdin-Backup-... criada no passo 1. Reinstala Wi-Fi, drivers e os programas disponíveis no winget. Seus arquivos pessoais ficam na subpasta Pessoal para você copiar de volta." Style="{StaticResource Sub}" Margin="0,0,0,10"/>
                <Button x:Name="btnRestaurarPC" Content="Restaurar Wi-Fi, drivers e programas" HorizontalAlignment="Left"/>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>

        <!-- ===================== PERIFÉRICOS ===================== -->

        <!-- ===================== ODIN TV ===================== -->
        <ScrollViewer x:Name="pTv" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <!-- Faixa de destaque (mesmo desenho no Celular e na TV) -->
            <Border x:Name="bdTvHero" CornerRadius="16" BorderThickness="1" BorderBrush="#665CA8FF" Height="170" Margin="0,0,12,12" ClipToBounds="True">
              <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="1,0"><GradientStop Color="#FF0A286E" Offset="0"/><GradientStop Color="#FF06163C" Offset="0.5"/><GradientStop Color="#FF1046B4" Offset="1"/></LinearGradientBrush></Border.Background>
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <Viewbox Grid.ColumnSpan="3" Stretch="Fill" IsHitTestVisible="False">
                  <Canvas Width="1400" Height="170">
                    <Path Data="M700,170 C900,120 1100,40 1400,20" StrokeThickness="2" Stroke="#805CC2FF"/>
                    <Path Data="M820,170 C1000,140 1200,80 1400,70" StrokeThickness="1.2" Stroke="#4D5CC2FF"/>
                  </Canvas>
                </Viewbox>
                <Image x:Name="imgTvHero" Height="164" Margin="6,0,0,0" Stretch="Uniform" VerticalAlignment="Center"/>
                <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="26,0,16,0">
                  <TextBlock x:Name="tTvHeroTit" Text="Sua TV sempre conectada!" FontSize="32" FontWeight="Bold" Foreground="#FFFFFFFE" FontFamily="Segoe UI Variable Display, Segoe UI" TextTrimming="CharacterEllipsis"/>
                  <TextBlock x:Name="tTvHeroSub" Text="Controle, transmita, faça diagnóstico e gerencie apps da sua Android TV / Google TV pela rede." FontSize="16" Foreground="#FFC3D2EA" TextWrapping="Wrap" Margin="0,6,0,0" MaxWidth="640" HorizontalAlignment="Left"/>
                </StackPanel>
                <Grid Grid.Column="2" Margin="0,14,24,14" MinWidth="190">
                  <Border x:Name="bdTvHeroChip" VerticalAlignment="Top" HorizontalAlignment="Right" CornerRadius="10" Padding="9,2" Background="#1F22C55E" BorderBrush="#5922C55E" BorderThickness="1">
                    <StackPanel Orientation="Horizontal"><Ellipse x:Name="elTvHeroChip" Width="7" Height="7" Fill="#FF22C55E" Margin="0,0,6,0" VerticalAlignment="Center"/><TextBlock x:Name="tTvHeroChip" Text="TV não conectada" FontSize="12" Foreground="#FF4ADE80"/></StackPanel>
                  </Border>
                  <Button x:Name="btnTvComoAtivar" VerticalAlignment="Center" HorizontalAlignment="Right" Padding="22,10" FontSize="15" Margin="0,24,0,0" ToolTip="Como ligar a depuração na TV">
                    <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE768;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Como ativar na TV"/></StackPanel>
                  </Button>
                </Grid>
              </Grid>
            </Border>
            <WrapPanel x:Name="wpTvAbas" Margin="0,0,0,12"/>
            <StackPanel x:Name="spApkTv"/>
            <Grid x:Name="gdTvBase">
              <Grid.ColumnDefinitions><ColumnDefinition Width="232"/><ColumnDefinition/><ColumnDefinition Width="320"/></Grid.ColumnDefinitions>
              <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
              <Border Style="{StaticResource Card}">
                <Grid VerticalAlignment="Center">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
                  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                  <Image x:Name="imgTvDev" Grid.ColumnSpan="2" Height="104" Stretch="Uniform" Margin="0,0,0,10" Opacity="0.45"/>
                  <StackPanel x:Name="spTvDevTxt" Grid.Row="1" Grid.ColumnSpan="2" VerticalAlignment="Center">
                  <TextBlock x:Name="tTvDevEstado" Text="TV não conectada" FontSize="19" FontWeight="SemiBold" HorizontalAlignment="Center" Foreground="#9A9AA5"/>
                  <TextBlock x:Name="tTvDevNome" FontSize="14" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  <TextBlock x:Name="tTvDevSub" Style="{StaticResource Sub}" FontSize="12.5" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap"/>
                  <Button x:Name="btnTvDesconectar" Content="Conectar" Style="{StaticResource Ghost}" HorizontalAlignment="Stretch" Margin="0,12,0,0"/>
                  </StackPanel>
                </Grid>
              </Border>
            <Border Grid.Column="1" Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="btnTvProcurar" Style="{StaticResource Ghost}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE7F4;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Procurar TVs na rede"/></StackPanel></Button>
                  </StackPanel>
                  <Border x:Name="bdTvConIc" Width="44" Height="44" CornerRadius="22" BorderThickness="2" BorderBrush="#9A9AA5" Margin="0,0,14,8" VerticalAlignment="Center">
                    <TextBlock x:Name="tTvConIc" Text="&#xE73E;" FontFamily="{StaticResource Icons}" FontSize="18" Foreground="#9A9AA5" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <StackPanel VerticalAlignment="Center" Margin="0,0,0,8">
                    <TextBlock Text="Conexão" Style="{StaticResource H2}" Margin="0"/>
                    <TextBlock x:Name="tTvConSub" Text="TV não conectada." Style="{StaticResource Sub}" FontSize="12.5"/>
                  </StackPanel>
                </DockPanel>
                <Border Height="1" Background="#2E2E34" Margin="0,8,0,14"/>
                <StackPanel x:Name="spTvSalvos" Visibility="Collapsed">
                    <DockPanel Margin="0,0,0,10">
                      <CheckBox x:Name="chkTvAuto" DockPanel.Dock="Right" Content="Conectar sozinho ao abrir esta aba" VerticalAlignment="Center" Margin="12,0,0,0"/>
                      <StackPanel>
                        <TextBlock Text="TVs e TV Box salvas" Style="{StaticResource H2}" FontSize="15" Margin="0"/>
                        <TextBlock Text="Conecte com um clique. Botão direito numa TV: renomear ou esquecer." Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap"/>
                      </StackPanel>
                    </DockPanel>
                    <WrapPanel x:Name="wpTvSalvos"/>
                    <TextBlock x:Name="tTvSalvosRes" FontSize="12.5" TextWrapping="Wrap" Visibility="Collapsed" Margin="0,0,0,4"/>
                    <Border Height="1" Background="#2E2E34" Margin="0,6,0,14"/>
                  </StackPanel>
                <TextBlock x:Name="tTvNovoTit" Text="Conectar à TV ou TV Box" Style="{StaticResource H2}" FontSize="15"/>
                <WrapPanel>
                  <TextBlock Text="IP da TV" VerticalAlignment="Center" Margin="0,0,8,8" Style="{StaticResource Sub}"/>
                  <TextBox x:Name="txtTvIp" Width="190" Margin="0,0,8,8" ToolTip="Ex.: 192.168.1.50 (veja em Configurações > Rede da TV)"/>
                  <Button x:Name="btnTvConnect" Content="Conectar"/>
                  <Border x:Name="bdTvStatusChip" CornerRadius="12" Padding="10,4" Margin="2,0,0,8" VerticalAlignment="Center" Background="#2C2C32" BorderBrush="#3A3A42" BorderThickness="1">
                    <TextBlock x:Name="tTvStatus" Text="Desconectada" FontSize="12.5" Foreground="#9A9AA5"/>
                  </Border>
                </WrapPanel>
                <TextBlock Text="Na primeira vez, aceite o aviso &quot;Permitir depuração&quot; que aparece na TV. O ADB é o mesmo do Celular." Style="{StaticResource Sub}" FontSize="11.5"/>
              </StackPanel>
            </Border>
              <Border Grid.Column="2" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Instalar APK" Style="{StaticResource H2}" Margin="0,0,0,2"/>
                  <TextBlock Text="Enviar arquivo para a TV" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,12"/>
                  <Grid>
                    <Rectangle RadiusX="14" RadiusY="14" Stroke="#4A4A52" StrokeThickness="1.5" StrokeDashArray="4 3"/>
                    <Grid x:Name="gdTvApk" Margin="18,20">
                      <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                      <TextBlock x:Name="tTvApkIc" Grid.ColumnSpan="2" Text="&#xE898;" FontFamily="{StaticResource Icons}" FontSize="30" HorizontalAlignment="Center" Foreground="#C8C8D0"/>
                      <TextBlock x:Name="tTvApkTxt" Grid.Row="1" Grid.ColumnSpan="2" TextWrapping="Wrap" Text="Arraste arquivos APK para a janela ou clique para selecionar." TextAlignment="Center" HorizontalAlignment="Center" Style="{StaticResource Sub}" Margin="0,10,0,16"/>
                      <Button x:Name="btnTvApk3" Grid.Row="2" Grid.ColumnSpan="2" HorizontalAlignment="Stretch" Padding="16,10" Margin="0"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE8E5;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Escolher APK"/></StackPanel></Button>
                    </Grid>
                  </Grid>
                  <Button x:Name="btnTvEnviarArq" Style="{StaticResource Ghost}" Background="Transparent" BorderBrush="Transparent" HorizontalAlignment="Center" Margin="0,8,0,0" FontSize="12.5" Content="Enviar arquivos (vídeos, fotos, músicas)"/>
                </StackPanel>
              </Border>
            </Grid>
            <Border x:Name="bdTvControle" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Controle remoto" Style="{StaticResource H2}"/>
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
                  <Border Background="#1A1A1F" BorderBrush="#2E2E36" BorderThickness="1" CornerRadius="40" Padding="16,14" Margin="0,0,24,0" Width="236" VerticalAlignment="Top">
                  <StackPanel>
                  <TextBlock Text="Clique no controle e use as setas, Enter e Esc do teclado. Rodinha = volume." FontSize="11" Foreground="#9A9AA5" TextWrapping="Wrap" TextAlignment="Center" Margin="0,0,0,12"/>
                  <Border x:Name="bdRemote" Focusable="True" Background="#26000000" BorderBrush="#17FFFFFF" BorderThickness="2" CornerRadius="90" Width="180" Height="180" Cursor="Hand" HorizontalAlignment="Center">
                    <Grid x:Name="gRemote" Margin="10">
                      <Grid.RowDefinitions><RowDefinition/><RowDefinition/><RowDefinition/></Grid.RowDefinitions>
                      <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
                      <Button Grid.Column="1" Tag="19" Content="&#xE70E;" Style="{StaticResource IconBtn}"/>
                      <Button Grid.Row="1" Tag="21" Content="&#xE76B;" Style="{StaticResource IconBtn}"/>
                      <Button Grid.Row="1" Grid.Column="1" Tag="23" Content="OK" FontFamily="Segoe UI" FontWeight="SemiBold" Width="48" Height="48" Margin="0" Padding="0"/>
                      <Button Grid.Row="1" Grid.Column="2" Tag="22" Content="&#xE76C;" Style="{StaticResource IconBtn}"/>
                      <Button Grid.Row="2" Grid.Column="1" Tag="20" Content="&#xE70D;" Style="{StaticResource IconBtn}"/>
                    </Grid>
                  </Border>
                    <UniformGrid x:Name="wpRemote" Columns="3" Margin="0,16,0,0">
                      <Button Tag="4" ToolTip="Voltar" Style="{StaticResource Ghost}" Margin="3" Padding="0" Height="40"><TextBlock Text="&#xE72B;" FontFamily="{StaticResource Icons}"/></Button>
                      <Button Tag="3" ToolTip="Início" Style="{StaticResource Ghost}" Margin="3" Padding="0" Height="40"><TextBlock Text="&#xE80F;" FontFamily="{StaticResource Icons}"/></Button>
                      <Button Tag="82" ToolTip="Menu" Style="{StaticResource Ghost}" Margin="3" Padding="0" Height="40"><TextBlock Text="&#xE700;" FontFamily="{StaticResource Icons}"/></Button>
                      <Button Tag="25" ToolTip="Volume −" Style="{StaticResource Ghost}" Margin="3" Padding="0" Height="40"><TextBlock Text="&#xE993;" FontFamily="{StaticResource Icons}"/></Button>
                      <Button Tag="85" ToolTip="Tocar / pausar" Style="{StaticResource Ghost}" Margin="3" Padding="0" Height="40"><TextBlock Text="&#xE768;" FontFamily="{StaticResource Icons}"/></Button>
                      <Button Tag="24" ToolTip="Volume +" Style="{StaticResource Ghost}" Margin="3" Padding="0" Height="40"><TextBlock Text="&#xE995;" FontFamily="{StaticResource Icons}"/></Button>
                      <Button Tag="164" ToolTip="Mudo" Style="{StaticResource Ghost}" Margin="3" Padding="0" Height="40"><TextBlock Text="&#xE74F;" FontFamily="{StaticResource Icons}"/></Button>
                      <Button Tag="176" ToolTip="Configurações da TV" Style="{StaticResource Ghost}" Margin="3" Padding="0" Height="40"><TextBlock Text="&#xE713;" FontFamily="{StaticResource Icons}"/></Button>
                      <Button Tag="26" ToolTip="Ligar / desligar" Style="{StaticResource Danger}" Margin="3" Padding="0" Height="40"><TextBlock Text="&#xE7E8;" FontFamily="{StaticResource Icons}"/></Button>
                    </UniformGrid>
                  </StackPanel>
                  </Border>
                  <StackPanel Grid.Column="1">
                    <DockPanel Margin="0,6,0,0">
                      <Button x:Name="btnRcSend" DockPanel.Dock="Right" Content="Digitar na TV" Margin="8,0,0,0"/>
                      <TextBox x:Name="txtRcText" ToolTip="Ex.: a senha do Wi-Fi ou uma busca no YouTube. Deixe o campo de texto aberto na TV antes."/>
                    </DockPanel>
                    <TextBlock Text="Abrir na TV" FontWeight="SemiBold" Margin="0,12,0,6"/>
                    <WrapPanel x:Name="wpTvApps"/>
                    <TextBlock Text="Ações rápidas" FontWeight="SemiBold" Margin="0,8,0,6"/>
                    <WrapPanel>
                      <Button x:Name="btnTvShot" Style="{StaticResource Ghost}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE749;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Print da tela"/></StackPanel></Button>
                      <Button x:Name="btnTvEspelhar" Style="{StaticResource Ghost}"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE7F4;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Ver a tela da TV no PC"/></StackPanel></Button>
                      <Button x:Name="btnTvTransmitir" Style="{StaticResource Ghost}" ToolTip="Envia vídeos, fotos, músicas ou APK do PC para a TV e abre"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE8B7;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Transmitir arquivo / APK"/></StackPanel></Button>
                      <Button x:Name="btnTvLink" Style="{StaticResource Ghost}" ToolTip="Abre na TV o link escrito no campo acima (ou digita o texto)"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE8D2;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Enviar texto/link"/></StackPanel></Button>
                      <Button x:Name="btnTvShotSalvar" Content="Abrir print" Style="{StaticResource Ghost}" Visibility="Collapsed"/>
                    </WrapPanel>
                    <Image x:Name="imgTvShot" MaxHeight="220" HorizontalAlignment="Left" Margin="0,8,0,0" Visibility="Collapsed"/>
                    <TextBlock Text="Dica: clique no círculo e use as setas, Enter, Backspace (voltar), espaço (play/pause) e + / − (volume) do teclado." Style="{StaticResource Sub}" FontSize="12" Margin="0,8,0,0"/>
                  </StackPanel>
                </Grid>
              </StackPanel>
            </Border>
            <StackPanel x:Name="spAnTv"/>
            <Grid x:Name="gdTvDiag">
              <Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="2*"/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <DockPanel>
                    <StackPanel DockPanel.Dock="Right" HorizontalAlignment="Right">
                      <TextBlock x:Name="tTvScore" Text="--" FontSize="40" FontWeight="Bold" HorizontalAlignment="Center"/>
                      <TextBlock Text="nota de saúde" Style="{StaticResource Sub}" HorizontalAlignment="Center"/>
                    </StackPanel>
                    <StackPanel>
                      <TextBlock Text="Diagnóstico" Style="{StaticResource H2}"/>
                      <Button x:Name="btnTvDiag" Content="Fazer diagnóstico" HorizontalAlignment="Left"/>
                    </StackPanel>
                  </DockPanel>
                  <UniformGrid x:Name="ugTvDiag" Columns="3" Margin="0,8,0,8"/>
                  <TextBlock x:Name="tTvAnimAtual" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,6"/>
                  <TextBox x:Name="txtTvInfo" Visibility="Collapsed" IsReadOnly="True" FontFamily="Consolas" Background="Transparent" BorderThickness="0" TextWrapping="Wrap" MinHeight="260" Margin="0,8,0,0" Text="Conecte a TV e clique em Fazer diagnóstico."/>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Limpeza e desempenho" Style="{StaticResource H2}"/>
                  <WrapPanel>
                    <Button x:Name="btnTvLimpar" Content="Limpar cache dos apps"/>
                    <Button x:Name="btnTvRam" Content="Liberar RAM"/>
                    <Button x:Name="btnTvAnim05" Content="Animações 0,5x" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnTvAnimOff" Content="Sem animações" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnTvAnim1" Content="Animações normais" Style="{StaticResource Ghost}"/>
                    <Button x:Name="btnTvApk" Content="Instalar APK" Style="{StaticResource Ghost}"/>
                    
                    <Button x:Name="btnTvReboot" Content="Reiniciar TV" Style="{StaticResource Danger}"/>
                  </WrapPanel>
                  <TextBlock Text="Dica: na TV, Sem animações + remover o bloatware é o que mais deixa o menu rápido." Style="{StaticResource Sub}" FontSize="11" Margin="0,6,0,0"/>
                </StackPanel>
              </Border>
            </Grid>
            <Border x:Name="bdTvInstalar" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Instalar apps na TV" Style="{StaticResource H2}"/>
                <TextBlock Text="Escolha um app e o ROdin abre a página dele na Play Store da TV: é só confirmar com o controle. Para um arquivo .apk do PC, use Instalar APK (ou arraste para a janela)." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnTvLoja" Content="Abrir na Play Store da TV"/>
                  <Button x:Name="btnTvApk2" Content="Instalar APK do PC" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnTvAbrir" Content="Abrir o app na TV" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <ListView x:Name="lvTvLoja" Height="250">
                  <ListView.View><GridView>
                    <GridViewColumn Header="App" Width="200" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Para que serve" Width="460" DisplayMemberBinding="{Binding Desc}"/>
                    <GridViewColumn Header="Na TV" Width="110" DisplayMemberBinding="{Binding Status}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
            <Border x:Name="bdTvBloat" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Apps e bloatware da TV" Style="{StaticResource H2}"/>
                <TextBlock Text="Remoção só para o usuário (--user 0): nada é apagado da ROM e dá para restaurar. Em apps do sistema da TV, remova só o que você conhece." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <Button x:Name="btnTvApps" Content="Carregar apps" Style="{StaticResource Ghost}"/>
                  <ComboBox x:Name="cbTvFiltro" Width="230" Margin="0,0,8,8" VerticalContentAlignment="Center">
                    <ComboBoxItem IsSelected="True">Bloatware sugerido</ComboBoxItem>
                    <ComboBoxItem>Apps que eu instalei</ComboBoxItem>
                    <ComboBoxItem>Todos os apps do sistema</ComboBoxItem>
                    <ComboBoxItem>Removidos / desativados</ComboBoxItem>
                    <ComboBoxItem>Menos usados (apps instalados)</ComboBoxItem>
                  </ComboBox>
                  <TextBox x:Name="txtTvBusca" Width="200" Margin="0,0,8,8"/>
                  <Button x:Name="btnTvRemover" Content="Remover" Style="{StaticResource Danger}"/>
                  <Button x:Name="btnTvDesativar" Content="Desativar" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnTvRestaurar" Content="Restaurar / reativar" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnTvAntigos" Content="Marcar sem uso há 90+ dias" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <TextBlock x:Name="tTvUso" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,6"/>
                <ListView x:Name="lvTv" Height="340" SelectionMode="Extended">
                  <ListView.View><GridView>
                    <GridViewColumn Header="App" Width="220" DisplayMemberBinding="{Binding Nome}"/>
                    <GridViewColumn Header="Pacote" Width="300" DisplayMemberBinding="{Binding Pacote}"/>
                    <GridViewColumn Header="Último uso" Width="130" DisplayMemberBinding="{Binding Uso}"/>
                    <GridViewColumn Header="Tamanho" Width="90" DisplayMemberBinding="{Binding Tamanho}"/>
                    <GridViewColumn Header="Tipo" Width="110" DisplayMemberBinding="{Binding Tipo}"/>
                    <GridViewColumn Header="Estado" Width="100" DisplayMemberBinding="{Binding Estado}"/>
                  </GridView></ListView.View>
                </ListView>
              </StackPanel>
            </Border>
            <Border x:Name="bdTvRodape" Background="#1E1E22" BorderBrush="#26262C" BorderThickness="1" CornerRadius="14" Padding="16,6" Margin="0,0,12,12">
              <DockPanel>
                <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
                  <Button x:Name="btnTvRodDiag" Style="{StaticResource Ghost}" Background="Transparent" BorderBrush="Transparent" Margin="0"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE9D9;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Diagnóstico"/></StackPanel></Button>
                  <Button x:Name="btnTvRodLimpeza" Style="{StaticResource Ghost}" Background="Transparent" BorderBrush="Transparent" Margin="0"><StackPanel Orientation="Horizontal"><TextBlock Text="&#xE74D;" FontFamily="{StaticResource Icons}" Margin="0,0,8,0" VerticalAlignment="Center"/><TextBlock Text="Limpeza"/></StackPanel></Button>
                  <Button x:Name="btnTvRodMais" Style="{StaticResource Ghost}" Background="Transparent" BorderBrush="Transparent" Margin="0"><StackPanel Orientation="Horizontal"><TextBlock Text="Mais opções"/><TextBlock Text="&#xE70D;" FontFamily="{StaticResource Icons}" FontSize="11" Margin="8,0,0,0" VerticalAlignment="Center"/></StackPanel></Button>
                </StackPanel>
                <DockPanel VerticalAlignment="Center">
                  <TextBlock x:Name="tTvRodIc" Text="&#xE73E;" FontFamily="{StaticResource Icons}" Foreground="#6CCB5F" FontSize="14" Margin="0,0,10,0" VerticalAlignment="Center"/>
                  <TextBlock x:Name="tTvRodape" TextTrimming="CharacterEllipsis" Text="Pronto para uso" VerticalAlignment="Center" FontSize="13"/>
                </DockPanel>
              </DockPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>
        <!-- ===================== CONFIGURAÇÕES ===================== -->
        <ScrollViewer x:Name="pConfig" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="28,24,16,12">
            <TextBlock Text="Configurações" Style="{StaticResource H1}"/>
            <TextBlock Text="Automação, alertas e comportamento do ROdin." Style="{StaticResource Sub}" Margin="0,0,0,12"/>
            <Grid Margin="0,0,12,8">
              <TextBox x:Name="tbCfgBusca"/>
              <TextBlock x:Name="tCfgBuscaDica" Text="Procurar configuração (ex.: tema, bandeja, alerta, backup)" IsHitTestVisible="False" Foreground="#80FFFFFF" Margin="10,0,0,0" VerticalAlignment="Center"/>
            </Grid>
            <WrapPanel x:Name="wpCfgSecoes" Margin="0,0,0,10"/>
            <Border x:Name="bdCfgAparencia" Tag="Aparência|tema cor destaque mica animações claro escuro" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Aparência" Style="{StaticResource H2}"/>
                <CheckBox x:Name="chkMica" Content="Efeito transparente (Mica)"/>
                <CheckBox x:Name="chkAnimacoes" Content="Animações (troca de página com desfoque e cartões que sobem ao passar o mouse)" IsChecked="True"/>
                <TextBlock Text="Tema" FontWeight="SemiBold" Margin="0,14,0,2"/>
                <TextBlock Text="Vidro escuro é o padrão. Seguir o Windows usa o claro ou o escuro conforme o modo do Windows (Configurações &gt; Personalização &gt; Cores). O botão de sol/lua no topo troca entre claro e escuro." Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,8"/>
                <WrapPanel x:Name="wpTema"/>
                <TextBlock Text="Cor de destaque" FontWeight="SemiBold" Margin="0,10,0,6"/>
                <WrapPanel x:Name="wpAccent"/>
                <TextBlock x:Name="tAccentInfo" Style="{StaticResource Sub}" FontSize="12" Margin="0,6,0,0" Text="Muda o item aceso no menu, os botões e as barras. Aplica ao reiniciar o ROdin."/>
              </StackPanel>
            </Border>
            <Border x:Name="bdCfgTamanho" Tag="Tamanho e atalhos|densidade tamanho texto interface escala arquivo tema importar exportar atalho área de trabalho menu iniciar" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Tamanho e atalhos" Style="{StaticResource H2}"/>
                <TextBlock Text="Densidade" FontWeight="SemiBold" Margin="0,0,0,6"/>
                <WrapPanel x:Name="wpDensidade"/>
                <TextBlock Text="Tamanho do texto e da interface" FontWeight="SemiBold" Margin="0,10,0,6"/>
                <WrapPanel x:Name="wpEscala"/>
                <TextBlock Text="Arquivo de tema" FontWeight="SemiBold" Margin="0,10,0,6"/>
                <WrapPanel>
                  <Button x:Name="btnTemaImportar" Content="Importar tema..." Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnTemaExportar" Content="Exportar tema..." Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnTemaPadrao" Content="Restaurar padrão" Style="{StaticResource Ghost}" Foreground="#FF99A4"/>
                </WrapPanel>
                <WrapPanel Margin="0,10,0,0">
                  <Button x:Name="btnAtalho" Content="Criar atalho na Área de Trabalho" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnAtalhoIniciar" Content="Criar atalho no Menu Iniciar" Style="{StaticResource Ghost}"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Grid x:Name="gdCfgIni" Tag="Inicialização e alertas|bandeja windows iniciar temperatura alerta driver nvidia disco ssd">
              <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Inicialização e bandeja" Style="{StaticResource H2}"/>
                  <CheckBox x:Name="chkIniciarWin" Content="Iniciar o ROdin junto com o Windows (na bandeja)"/>
                  <CheckBox x:Name="chkBandeja" Content="Ao fechar, continuar rodando na bandeja"/>
                  <CheckBox x:Name="chkAbertura" Content="Mostrar a tela de abertura ao abrir o ROdin"/>
                  <DockPanel Margin="0,6,0,4">
                    <TextBlock Text="Seu nome (para a saudação)" VerticalAlignment="Center" Margin="0,0,10,0"/>
                    <TextBox x:Name="tbCfgNome" Width="180" HorizontalAlignment="Left" VerticalContentAlignment="Center" Padding="6,4"/>
                  </DockPanel>
                  <CheckBox x:Name="chkIniciarAtraso" Content="Abrir 1 minuto depois do Windows (boot mais leve)" Margin="28,0,0,4"/>
                  <TextBlock Text="Na bandeja (perto do relógio) o ROdin mostra CPU, GPU e temperatura ao passar o mouse, e o menu tem atalho para o Modo Partida." Style="{StaticResource Sub}" FontSize="12" Margin="0,6,0,0"/>
                </StackPanel>
              </Border>
              <Border Grid.Column="1" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Alertas" Style="{StaticResource H2}"/>
                  <CheckBox x:Name="chkAlertaTemp" Content="Avisar quando a temperatura passar do limite"/>
                  <WrapPanel Margin="28,2,0,6">
                    <TextBlock Text="GPU" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBox x:Name="txtLimGpu" Width="54" Margin="0,0,4,0"/><TextBlock Text="°C" VerticalAlignment="Center" Margin="0,0,18,0"/>
                    <TextBlock Text="CPU" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBox x:Name="txtLimCpu" Width="54" Margin="0,0,4,0"/><TextBlock Text="°C" VerticalAlignment="Center"/>
                  </WrapPanel>
                  <CheckBox x:Name="chkDriverNv" Content="Verificar driver novo da NVIDIA uma vez por dia"/>
                  <CheckBox x:Name="chkAlertaDisco" Content="Avisar quando um disco estiver quase cheio (menos de 10%)"/>
                  <CheckBox x:Name="chkAlertaSmart" Content="Avisar se a saúde de um SSD/HD cair"/>
                  <CheckBox x:Name="chkAlertaStartup" Content="Avisar quando um programa novo abrir com o Windows"/>
                  <CheckBox x:Name="chkAlertaJogo" Content="Silenciar alertas durante jogos e Modo Partida" IsChecked="True"/>
                </StackPanel>
              </Border>
            </Grid>
            <Border x:Name="bdCfgNet" Tag="Internet e privacidade|internet privacidade icones ping conexao google play" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Internet e privacidade" Style="{StaticResource H2}"/>
                <CheckBox x:Name="chkIconesNet" Content="Baixar ícones e nomes dos apps (Google e Play Store)"/>
                <CheckBox x:Name="chkPingPainel" Content="Medir o ping no Painel (Cloudflare, 1.1.1.1)"/>
                <TextBlock Text="Desligando, o ROdin não faz mais essas conexões. Os ícones que já foram baixados continuam aparecendo. O teste de velocidade e o diagnóstico de rede continuam funcionando quando você clicar neles." Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,0"/>
              </StackPanel>
            </Border>
            <Border x:Name="bdCfgManut" Tag="Manutenção automática|semanal agendar limpeza ponto restauração winget" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Manutenção automática semanal" Style="{StaticResource H2}"/>
                <TextBlock Text="Cria um ponto de restauração, limpa os temporários e atualiza os programas pelo winget, sem você precisar abrir o ROdin." Style="{StaticResource Sub}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <CheckBox x:Name="chkManut" Content="Ativar toda" VerticalAlignment="Center"/>
                  <ComboBox x:Name="cbManutDia" Width="140" Margin="0,0,8,8">
                    <ComboBoxItem Tag="Sunday" IsSelected="True">Domingo</ComboBoxItem><ComboBoxItem Tag="Monday">Segunda</ComboBoxItem><ComboBoxItem Tag="Tuesday">Terça</ComboBoxItem>
                    <ComboBoxItem Tag="Wednesday">Quarta</ComboBoxItem><ComboBoxItem Tag="Thursday">Quinta</ComboBoxItem><ComboBoxItem Tag="Friday">Sexta</ComboBoxItem><ComboBoxItem Tag="Saturday">Sábado</ComboBoxItem>
                  </ComboBox>
                  <TextBlock Text="às" VerticalAlignment="Center" Margin="0,0,8,8"/>
                  <TextBox x:Name="txtManutHora" Width="70" Margin="0,0,12,8" Text="10:00"/>
                  <Button x:Name="btnManutSalvar" Content="Salvar agendamento"/>
                  <Button x:Name="btnManutAgora" Content="Rodar agora" Style="{StaticResource Ghost}"/>
                </WrapPanel>
                <TextBlock x:Name="tManut" Style="{StaticResource Sub}" FontSize="12"/>
                <TextBlock x:Name="tManutUlt" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0"/>
              </StackPanel>
            </Border>
            <Border x:Name="bdCfgTeclas" Tag="Atalhos de teclado|tecla ctrl alt hotkey abrir partida" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Atalhos de teclado" Style="{StaticResource H2}"/>
                <CheckBox x:Name="chkHotAbrir" Content="Ctrl + Alt + R abre o ROdin de qualquer lugar"/>
                <CheckBox x:Name="chkHotPartida" Content="Ctrl + Alt + P liga e desliga o Modo Partida"/>
                <TextBlock Text="Dentro do ROdin: Ctrl + K abre a busca de funções." Style="{StaticResource Sub}" FontSize="12" Margin="0,4,0,0"/>
              </StackPanel>
            </Border>
            <Border x:Name="bdCfgBackup" Tag="Backup das configurações|exportar importar arquivo tema perfis kits tvs" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Backup das configurações" Style="{StaticResource H2}"/>
                <TextBlock Text="Salva tudo num arquivo só: tema, perfis de jogos, kits, alertas, TVs salvas, histórico de mudanças. Útil antes de formatar." Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,8" TextWrapping="Wrap"/>
                <WrapPanel>
                  <Button x:Name="btnCfgExportar" Content="Exportar configurações..."/>
                  <Button x:Name="btnCfgImportar" Content="Importar..." Style="{StaticResource Ghost}"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border x:Name="bdCfgDados" Tag="Dados e privacidade|pasta dados histórico atividade log limpar" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Dados e privacidade" Style="{StaticResource H2}"/>
                <TextBlock x:Name="tCfgDados" Style="{StaticResource Sub}" FontSize="12" Margin="0,0,0,8" TextWrapping="Wrap"/>
                <WrapPanel>
                  <Button x:Name="btnAbrirDados2" Content="Abrir a pasta" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnLimparHistAtiv" Content="Limpar histórico de atividade" Style="{StaticResource Ghost}"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border x:Name="bdCfgSobre" Tag="Sobre e atualizações|versão atualizar novidades relatar problema github" Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Sobre" Style="{StaticResource H2}"/>
                <TextBlock x:Name="tSobre" Style="{StaticResource Sub}"/>
                <UniformGrid Columns="3" Margin="0,12,0,0">
                  <Border Background="#1E1E22" CornerRadius="10" Padding="12,8" Margin="0,0,8,0"><StackPanel>
                    <TextBlock Text="Versão instalada" Style="{StaticResource Sub}" FontSize="12"/>
                    <TextBlock FontSize="15"><Run x:Name="rUpdVer" FontWeight="SemiBold"/><Run x:Name="rUpdVerSit" FontSize="12" Foreground="#86EFAC"/></TextBlock>
                  </StackPanel></Border>
                  <Border Background="#1E1E22" CornerRadius="10" Padding="12,8" Margin="0,0,8,0"><StackPanel>
                    <TextBlock Text="Onde procura versões novas" Style="{StaticResource Sub}" FontSize="12"/>
                    <TextBlock x:Name="tUpdOnde" FontSize="15" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" Text="Downloads"/>
                    <TextBlock Text="e GitHub, a cada hora" Style="{StaticResource Sub}" FontSize="11"/>
                  </StackPanel></Border>
                  <Border Background="#1E1E22" CornerRadius="10" Padding="12,8"><StackPanel>
                    <TextBlock Text="Versão anterior guardada" Style="{StaticResource Sub}" FontSize="12"/>
                    <TextBlock x:Name="tUpdAnt" FontSize="15" FontWeight="SemiBold" Text="nenhuma ainda"/>
                    <TextBlock x:Name="tUpdAntData" Style="{StaticResource Sub}" FontSize="11"/>
                  </StackPanel></Border>
                </UniformGrid>
                <CheckBox x:Name="chkUpd" Content="Procurar atualizações sozinho (ao abrir e a cada hora, mesmo perto do relógio)" Margin="0,10,0,4"/>
                <CheckBox x:Name="chkUpdToast" Content="Avisar com notificação do Windows quando sair versão nova" Margin="0,0,0,4"/>
                <TextBlock x:Name="tUpd" Style="{StaticResource Sub}" FontSize="12" TextWrapping="Wrap" Text="Baixou um Odin.zip novo? O ROdin vê sozinho na pasta Downloads e mostra a faixa para instalar. Não precisa extrair."/>
                <WrapPanel Margin="0,10,0,0">
                  <Button x:Name="btnUpdArquivo" Content="Instalar de um arquivo..."/>
                  <Button x:Name="btnUpdVoltar" Content="Voltar para a versão anterior" Style="{StaticResource Ghost}" Visibility="Collapsed"/>
                  <Button x:Name="btnUpd" Content="Procurar agora" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnUpdNow" Content="Instalar atualização" Visibility="Collapsed"/>
                  <Button x:Name="btnReport" Content="Reportar problema" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnRelatarGh" Content="Relatar no GitHub" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnNovidades" Content="Novidades" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnAbrirDados" Content="Abrir pasta de dados" Style="{StaticResource Ghost}"/>
                  <Button x:Name="btnAbrirLog" Content="Abrir log" Style="{StaticResource Ghost}"/>
                </WrapPanel>
              </StackPanel>
            </Border>
          </StackPanel>
        </ScrollViewer>
      </Grid>
      </DockPanel>
      </Border>

      <!-- Barra de atividade -->
      <Border Grid.Row="1" Background="#0AFFFFFF" BorderBrush="#12FFFFFF" BorderThickness="1,1,0,0">
        <DockPanel Margin="18,6,12,6">
          <DockPanel DockPanel.Dock="Top">
            <Button x:Name="btnLog" DockPanel.Dock="Right" Style="{StaticResource Ghost}" Content="Atividade  ▴" Margin="8,0,0,0" MinHeight="28" Padding="10,3" FontSize="12"/>
            <TextBlock x:Name="pbBusy" DockPanel.Dock="Left" Text="&#xE895;" FontFamily="{StaticResource Icons}" Foreground="__ACC__" VerticalAlignment="Center" Margin="0,0,10,0" Visibility="Hidden" RenderTransformOrigin="0.5,0.5">
              <TextBlock.RenderTransform><RotateTransform/></TextBlock.RenderTransform>
              <TextBlock.Triggers>
                <EventTrigger RoutedEvent="Loaded">
                  <BeginStoryboard><Storyboard><DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(RotateTransform.Angle)" From="0" To="360" Duration="0:0:1.2" RepeatBehavior="Forever"/></Storyboard></BeginStoryboard>
                </EventTrigger>
              </TextBlock.Triggers>
            </TextBlock>
            <TextBlock x:Name="tLastLog" Foreground="#C5C5C5" FontSize="12" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
          </DockPanel>
          <Border x:Name="bdAtiv" Visibility="Collapsed" Margin="0,8,0,2" Background="#26000000" CornerRadius="10" Padding="12,10">
            <DockPanel>
              <DockPanel DockPanel.Dock="Top" Margin="0,0,0,6">
                <WrapPanel DockPanel.Dock="Right">
                  <Button x:Name="btnAtivTudo" Content="Tudo" Style="{StaticResource Ghost}" MinHeight="26" Padding="10,2" FontSize="12" Margin="0,0,6,0"/>
                  <Button x:Name="btnAtivErros" Content="Erros" Style="{StaticResource Ghost}" MinHeight="26" Padding="10,2" FontSize="12" Margin="0,0,6,0"/>
                  <Button x:Name="btnAtivCopiar" Content="Copiar" Style="{StaticResource Ghost}" MinHeight="26" Padding="10,2" FontSize="12" Margin="0,0,6,0"/>
                  <Button x:Name="btnAtivLimpar" Content="Limpar" Style="{StaticResource Ghost}" MinHeight="26" Padding="10,2" FontSize="12" Margin="0"/>
                </WrapPanel>
                <TextBlock x:Name="tAtivTitulo" Text="Atividade" FontWeight="SemiBold" VerticalAlignment="Center"/>
              </DockPanel>
              <StackPanel x:Name="spRodando" DockPanel.Dock="Top"/>
              <TextBox x:Name="txtLog" Height="150" IsReadOnly="True" FontFamily="Consolas" FontSize="12" VerticalScrollBarVisibility="Auto" TextWrapping="Wrap" Background="Transparent" BorderThickness="0"/>
            </DockPanel>
          </Border>
        </DockPanel>
      </Border>
    </Grid>

    <!-- Boas-vindas (3 passos) -->
    <Grid x:Name="ovWelcome" Grid.ColumnSpan="2" Background="#B3050C10" Visibility="Collapsed">
      <Border x:Name="bdWelCard" Width="780" CornerRadius="24" Padding="34,26" BorderBrush="#26FFFFFF" BorderThickness="1" Background="#F2182E38" VerticalAlignment="Center" HorizontalAlignment="Center">
        <Border.Effect><DropShadowEffect BlurRadius="40" ShadowDepth="12" Opacity="0.5" Color="#000000"/></Border.Effect>
        <StackPanel>
          <StackPanel x:Name="spWelDots" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,0,0,18"/>
          <StackPanel x:Name="spWel1">
            <DockPanel>
              <Image x:Name="imgWelcome" Width="64" Height="64" Margin="0,0,16,0"/>
              <StackPanel VerticalAlignment="Center">
                <TextBlock Text="Bem-vindo ao ROdin" FontSize="28" FontWeight="Bold" FontFamily="Segoe UI Variable Display, Segoe UI"/>
                <TextBlock Text="A central gratuita do seu PC, do celular e da TV." Style="{StaticResource Sub}"/>
              </StackPanel>
            </DockPanel>
            <UniformGrid x:Name="ugWelRecursos" Columns="4" Margin="0,20,-10,8"/>
            <DockPanel Margin="0,4,0,8">
              <TextBlock Text="Como quer ser chamado?" FontWeight="SemiBold" VerticalAlignment="Center" Margin="0,0,12,0"/>
              <TextBox x:Name="tbWelNome" Width="220" HorizontalAlignment="Left" VerticalContentAlignment="Center" Padding="8,5"/>
            </DockPanel>
            <TextBlock Text="Para começar" FontWeight="SemiBold" Margin="0,6,0,2"/>
            <DockPanel Margin="0,6,0,6"><CheckBox x:Name="wPonto" DockPanel.Dock="Right" Style="{StaticResource Switch}" IsChecked="True" VerticalAlignment="Center"/><TextBlock VerticalAlignment="Center"><Run Text="Criar um ponto de restauração agora"/><Run Text="  (recomendado)" Foreground="#9D9D9D" FontSize="12"/></TextBlock></DockPanel>
            <DockPanel Margin="0,6,0,6"><CheckBox x:Name="wIniciar" DockPanel.Dock="Right" Style="{StaticResource Switch}" VerticalAlignment="Center"/><TextBlock Text="Abrir o ROdin junto com o Windows, na bandeja" VerticalAlignment="Center"/></DockPanel>
            <DockPanel Margin="0,6,0,6"><CheckBox x:Name="wAlertas" DockPanel.Dock="Right" Style="{StaticResource Switch}" IsChecked="True" VerticalAlignment="Center"/><TextBlock Text="Avisar quando a temperatura do PC passar do limite" VerticalAlignment="Center"/></DockPanel>
            <DockPanel Margin="0,6,0,6"><CheckBox x:Name="wUpdate" DockPanel.Dock="Right" Style="{StaticResource Switch}" IsChecked="True" VerticalAlignment="Center"/><TextBlock Text="Procurar atualizações do ROdin sozinho" VerticalAlignment="Center"/></DockPanel>
          </StackPanel>
          <StackPanel x:Name="spWel2" Visibility="Collapsed">
            <TextBlock Text="Escolha o visual" FontSize="28" FontWeight="Bold" FontFamily="Segoe UI Variable Display, Segoe UI"/>
            <TextBlock Text="Dá para mudar depois em Configurações &gt; Aparência." Style="{StaticResource Sub}"/>
            <UniformGrid x:Name="ugWelTemas" Columns="3" Margin="0,20,-12,4"/>
          </StackPanel>
          <StackPanel x:Name="spWel3" Visibility="Collapsed">
            <TextBlock x:Name="tWelPronto" Text="Tudo pronto!" FontSize="28" FontWeight="Bold" FontFamily="Segoe UI Variable Display, Segoe UI"/>
            <TextBlock Text="Por onde quer começar? Você também pode explorar o menu à esquerda ou apertar Ctrl+K para procurar qualquer coisa." Style="{StaticResource Sub}"/>
            <UniformGrid x:Name="ugWelInicio" Columns="3" Margin="0,20,-12,4"/>
          </StackPanel>
          <DockPanel Margin="0,20,0,0">
            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
              <Button x:Name="btnWelVoltar" Content="Voltar" Style="{StaticResource Ghost}" Visibility="Collapsed"/>
              <Button x:Name="btnWelcome" Content="Próximo  →" Padding="24,8" Margin="0"/>
            </StackPanel>
            <TextBlock Text="Tudo que o ROdin muda no Windows pode ser desfeito na Central Desfazer." Style="{StaticResource Sub}" FontSize="12" VerticalAlignment="Center" Margin="0,0,16,0"/>
          </DockPanel>
        </StackPanel>
      </Border>
    </Grid>

    <!-- Avisos que chegam com a janela aberta (empilhados no canto) -->
    <Grid x:Name="gdBanners" Grid.ColumnSpan="2" Width="380" Height="280" HorizontalAlignment="Right" VerticalAlignment="Bottom" Margin="0,0,20,20" Panel.ZIndex="50" ClipToBounds="False"/>

    <!-- Painel do sino -->
    <Popup x:Name="ppAvisos" Placement="Bottom" AllowsTransparency="True" StaysOpen="False" PopupAnimation="None" VerticalOffset="6">
      <Border x:Name="bdAvisos" Width="420" CornerRadius="20" Padding="14,14,14,10" Margin="14,4,14,24" BorderThickness="1" BorderBrush="#26FFFFFF" Background="#F2182E38" RenderTransformOrigin="1,0">
        <Border.Effect><DropShadowEffect BlurRadius="30" ShadowDepth="8" Opacity="0.45" Color="#000000"/></Border.Effect>
        <Border.RenderTransform><ScaleTransform x:Name="scAvisos" ScaleX="1" ScaleY="1"/></Border.RenderTransform>
        <StackPanel>
          <DockPanel Margin="2,0,2,0">
            <TextBlock x:Name="tAvMarcar" DockPanel.Dock="Right" Text="Marcar tudo como lido" Foreground="#60CDFF" FontSize="12" Cursor="Hand" VerticalAlignment="Center"/>
            <TextBlock Text="Avisos" FontSize="16" FontWeight="Bold" VerticalAlignment="Center"/>
            <TextBlock x:Name="tAvNovos" Margin="8,0,0,0" Foreground="#9D9D9D" FontSize="12" VerticalAlignment="Center"/>
          </DockPanel>
          <StackPanel x:Name="spAvFiltros" Orientation="Horizontal" Margin="0,10,0,6"/>
          <ScrollViewer MaxHeight="430" VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="spAvisos"/>
          </ScrollViewer>
          <Border BorderBrush="#2E2E34" BorderThickness="0,1,0,0" Margin="0,8,0,0" Padding="2,8,2,0">
            <DockPanel>
              <TextBlock x:Name="tAvLimpar" DockPanel.Dock="Right" Text="Limpar lista" Foreground="#60CDFF" FontSize="12" Cursor="Hand" VerticalAlignment="Center" Margin="10,0,0,0"/>
              <TextBlock Text="Com o ROdin na bandeja, os avisos também viram notificação do Windows." Foreground="#9D9D9D" FontSize="11.5" TextWrapping="Wrap"/>
            </DockPanel>
          </Border>
        </StackPanel>
      </Border>
    </Popup>

    <!-- Novidades da versão (depois de atualizar) -->
    <Grid x:Name="ovNovidades" Grid.ColumnSpan="2" Background="#B3050C10" Visibility="Collapsed">
      <Border x:Name="bdNovCard" Width="580" CornerRadius="24" Padding="30,26" BorderBrush="#26FFFFFF" BorderThickness="1" Background="#F2182E38" VerticalAlignment="Center" HorizontalAlignment="Center">
        <Border.Effect><DropShadowEffect BlurRadius="40" ShadowDepth="12" Opacity="0.5" Color="#000000"/></Border.Effect>
        <StackPanel>
          <DockPanel>
            <Image x:Name="imgNov" Width="48" Height="48" Margin="0,0,14,0"/>
            <StackPanel VerticalAlignment="Center">
              <TextBlock x:Name="tNovTit" FontSize="22" FontWeight="Bold" FontFamily="Segoe UI Variable Display, Segoe UI"/>
              <TextBlock Text="O que há de novo" Style="{StaticResource Sub}"/>
            </StackPanel>
          </DockPanel>
          <StackPanel x:Name="spNov" Margin="0,16,0,0"/>
          <DockPanel Margin="0,18,0,0">
            <Button x:Name="btnNovOk" DockPanel.Dock="Right" Content="Entendi" Padding="24,8" Margin="0"/>
            <Button x:Name="btnNovTudo" Content="Ver todas as novidades" Style="{StaticResource Ghost}" HorizontalAlignment="Left" Margin="0"/>
          </DockPanel>
        </StackPanel>
      </Border>
    </Grid>
  </Grid>
</Window>
'@
# fim: Janela
